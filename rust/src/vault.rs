use argon2::{Algorithm, Argon2, Params, Version};
use base64::{engine::general_purpose::STANDARD, Engine};
use chacha20poly1305::{
    aead::{Aead, KeyInit, Payload},
    Key, XChaCha20Poly1305, XNonce,
};
use serde::{Deserialize, Serialize};
use zeroize::Zeroizing;

const VAULT_VERSION: u32 = 1;
const KEY_LEN: usize = 32;
const SALT_LEN: usize = 16;
const NONCE_LEN: usize = 24;

const ARGON_M_COST_KIB: u32 = 65_536; // 64 MiB
const ARGON_T_COST: u32 = 3;
const ARGON_P_COST: u32 = 1;

const WRAPPED_KEY_AAD: &[u8] = b"ShieldX wrapped vault key v1";
const VAULT_DATA_AAD: &[u8] = b"ShieldX vault data v1";

#[derive(Debug, thiserror::Error)]
pub(crate) enum VaultError {
    #[error("invalid vault file")]
    InvalidVault,

    #[error("incorrect master password or corrupted vault")]
    UnlockFailed,

    #[error("encryption failed")]
    EncryptionFailed,

    #[error("secure random generation failed")]
    RandomFailed,

    #[error("key derivation failed")]
    KeyDerivationFailed,

    #[error("serialization failed")]
    SerializationFailed,
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub(crate) struct VaultData {
    pub entries: Vec<VaultEntry>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub(crate) struct VaultEntry {
    pub id: String,
    pub title: String,
    pub username: String,
    pub password: String,
    pub url: String,
    pub notes: String,
    #[serde(default)]
    pub category: String,
    #[serde(default)]
    pub favourite: bool,
    #[serde(default)]
    pub totp_secret: String,
    pub created_at: i64,
    pub updated_at: i64,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
struct KdfParams {
    salt: String,
    m_cost_kib: u32,
    t_cost: u32,
    p_cost: u32,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
struct VaultFile {
    version: u32,
    kdf: KdfParams,
    wrapped_key_nonce: String,
    wrapped_key: String,
    vault_nonce: String,
    ciphertext: String,
}

/// Structural check only: right shape, version, and field sizes.
/// Does not need the master password, so import can reject a bad file
/// before it replaces the current vault.
pub(crate) fn validate_vault_json(vault_json: &str) -> bool {
    let Ok(file) = serde_json::from_str::<VaultFile>(vault_json) else {
        return false;
    };
    if file.version != VAULT_VERSION {
        return false;
    }
    // Bound KDF params so a hostile file cannot make unlock allocate
    // unbounded memory or run forever.
    if !(8_192..=1_048_576).contains(&file.kdf.m_cost_kib)
        || !(1..=10).contains(&file.kdf.t_cost)
        || !(1..=8).contains(&file.kdf.p_cost)
    {
        return false;
    }
    decode_exact::<SALT_LEN>(&file.kdf.salt).is_ok()
        && decode_exact::<NONCE_LEN>(&file.wrapped_key_nonce).is_ok()
        && decode_exact::<NONCE_LEN>(&file.vault_nonce).is_ok()
        && decode(&file.wrapped_key).is_ok_and(|key| key.len() == KEY_LEN + 16)
        && decode(&file.ciphertext).is_ok_and(|data| data.len() > 16)
}

pub(crate) struct UnlockedVault {
    kdf: KdfParams,
    wrapped_key_nonce: String,
    wrapped_key: String,
    vault_key: Zeroizing<[u8; KEY_LEN]>,
    pub data: VaultData,
}

impl UnlockedVault {
    pub(crate) fn save(&self) -> Result<String, VaultError> {
        let plaintext =
            serde_json::to_vec(&self.data).map_err(|_| VaultError::SerializationFailed)?;
        let (vault_nonce, ciphertext) = encrypt(&self.vault_key, &plaintext, VAULT_DATA_AAD)?;
        let vault_file = VaultFile {
            version: VAULT_VERSION,
            kdf: self.kdf.clone(),
            wrapped_key_nonce: self.wrapped_key_nonce.clone(),
            wrapped_key: self.wrapped_key.clone(),
            vault_nonce: STANDARD.encode(vault_nonce),
            ciphertext: STANDARD.encode(ciphertext),
        };
        serde_json::to_string_pretty(&vault_file).map_err(|_| VaultError::SerializationFailed)
    }

    pub(crate) fn change_master_password(
        &mut self,
        current_password: &str,
        new_password: &str,
    ) -> Result<(), VaultError> {
        if new_password.is_empty() {
            return Err(VaultError::InvalidVault);
        }
        // Verify the current password unwraps the same vault key.
        let salt = decode_exact::<SALT_LEN>(&self.kdf.salt)?;
        let current_key = derive_master_key(current_password, &salt, &self.kdf)?;
        let nonce = decode_exact::<NONCE_LEN>(&self.wrapped_key_nonce)?;
        let wrapped = decode(&self.wrapped_key)?;
        let unwrapped = decrypt(&current_key, &nonce, &wrapped, WRAPPED_KEY_AAD)?;
        if unwrapped.as_slice() != &self.vault_key[..] {
            return Err(VaultError::UnlockFailed);
        }
        // Fresh salt, re-wrap the same vault key.
        let mut new_salt = [0u8; SALT_LEN];
        fill_random(&mut new_salt)?;
        let kdf = KdfParams {
            salt: STANDARD.encode(new_salt),
            m_cost_kib: ARGON_M_COST_KIB,
            t_cost: ARGON_T_COST,
            p_cost: ARGON_P_COST,
        };
        let new_key = derive_master_key(new_password, &new_salt, &kdf)?;
        let (wrapped_nonce, wrapped_key) = encrypt(&new_key, &self.vault_key[..], WRAPPED_KEY_AAD)?;
        self.kdf = kdf;
        self.wrapped_key_nonce = STANDARD.encode(wrapped_nonce);
        self.wrapped_key = STANDARD.encode(wrapped_key);
        Ok(())
    }
}

pub(crate) fn create_vault(master_password: &str, data: &VaultData) -> Result<String, VaultError> {
    Ok(create_vault_session(master_password, data.clone())?.0)
}

pub(crate) fn create_vault_session(
    master_password: &str,
    data: VaultData,
) -> Result<(String, UnlockedVault), VaultError> {
    if master_password.is_empty() {
        return Err(VaultError::InvalidVault);
    }

    let mut salt = [0u8; SALT_LEN];
    fill_random(&mut salt)?;

    let kdf = KdfParams {
        salt: STANDARD.encode(salt),
        m_cost_kib: ARGON_M_COST_KIB,
        t_cost: ARGON_T_COST,
        p_cost: ARGON_P_COST,
    };

    let master_key = derive_master_key(master_password, &salt, &kdf)?;

    let mut vault_key = Zeroizing::new([0u8; KEY_LEN]);
    fill_random(&mut vault_key[..])?;

    let (wrapped_key_nonce, wrapped_key) = encrypt(&master_key, &vault_key[..], WRAPPED_KEY_AAD)?;

    let session = UnlockedVault {
        kdf,
        wrapped_key_nonce: STANDARD.encode(wrapped_key_nonce),
        wrapped_key: STANDARD.encode(wrapped_key),
        vault_key,
        data,
    };
    let vault_json = session.save()?;
    Ok((vault_json, session))
}

pub(crate) fn unlock_vault(
    master_password: &str,
    vault_json: &str,
) -> Result<VaultData, VaultError> {
    Ok(unlock_vault_session(master_password, vault_json)?.data)
}

pub(crate) fn unlock_vault_session(
    master_password: &str,
    vault_json: &str,
) -> Result<UnlockedVault, VaultError> {
    let vault_file: VaultFile =
        serde_json::from_str(vault_json).map_err(|_| VaultError::InvalidVault)?;

    if vault_file.version != VAULT_VERSION {
        return Err(VaultError::InvalidVault);
    }

    validate_kdf_params(&vault_file.kdf)?;

    let salt = decode_exact::<SALT_LEN>(&vault_file.kdf.salt)?;
    let master_key = derive_master_key(master_password, &salt, &vault_file.kdf)?;

    let wrapped_key_nonce = decode_exact::<NONCE_LEN>(&vault_file.wrapped_key_nonce)?;
    let wrapped_key = decode(&vault_file.wrapped_key)?;

    let vault_key_bytes = decrypt(
        &master_key,
        &wrapped_key_nonce,
        &wrapped_key,
        WRAPPED_KEY_AAD,
    )?;

    if vault_key_bytes.len() != KEY_LEN {
        return Err(VaultError::UnlockFailed);
    }

    let mut vault_key = Zeroizing::new([0u8; KEY_LEN]);
    vault_key.copy_from_slice(&vault_key_bytes);

    let vault_nonce = decode_exact::<NONCE_LEN>(&vault_file.vault_nonce)?;
    let ciphertext = decode(&vault_file.ciphertext)?;

    let plaintext = decrypt(&vault_key, &vault_nonce, &ciphertext, VAULT_DATA_AAD)?;

    let data: VaultData =
        serde_json::from_slice(&plaintext).map_err(|_| VaultError::InvalidVault)?;

    Ok(UnlockedVault {
        kdf: vault_file.kdf,
        wrapped_key_nonce: vault_file.wrapped_key_nonce,
        wrapped_key: vault_file.wrapped_key,
        vault_key,
        data,
    })
}

/// Derives the sync auth key sent to the server. Domain-separated salt
/// from the vault key, so the server can never derive vault keys from it.
pub(crate) fn derive_auth_key(email: &str, master_password: &str) -> Result<String, VaultError> {
    let salt = format!("shieldx-sync-auth-v1:{}", email.trim().to_lowercase());
    let kdf = KdfParams {
        m_cost_kib: ARGON_M_COST_KIB,
        t_cost: ARGON_T_COST,
        p_cost: ARGON_P_COST,
        salt: String::new(),
    };
    let key = derive_master_key(master_password, salt.as_bytes(), &kdf)?;
    Ok(key.iter().map(|b| format!("{b:02x}")).collect())
}

fn derive_master_key(
    master_password: &str,
    salt: &[u8],
    kdf: &KdfParams,
) -> Result<Zeroizing<[u8; KEY_LEN]>, VaultError> {
    let params = Params::new(kdf.m_cost_kib, kdf.t_cost, kdf.p_cost, Some(KEY_LEN))
        .map_err(|_| VaultError::KeyDerivationFailed)?;

    let argon2 = Argon2::new(Algorithm::Argon2id, Version::V0x13, params);

    let mut key = Zeroizing::new([0u8; KEY_LEN]);

    argon2
        .hash_password_into(master_password.as_bytes(), salt, &mut key[..])
        .map_err(|_| VaultError::KeyDerivationFailed)?;

    Ok(key)
}

fn encrypt(
    key: &[u8; KEY_LEN],
    plaintext: &[u8],
    aad: &[u8],
) -> Result<([u8; NONCE_LEN], Vec<u8>), VaultError> {
    let mut nonce = [0u8; NONCE_LEN];
    fill_random(&mut nonce)?;

    let cipher =
        XChaCha20Poly1305::new(&Key::try_from(key.as_slice()).expect("key length is fixed"));

    let ciphertext = cipher
        .encrypt(
            XNonce::from_slice(&nonce),
            Payload {
                msg: plaintext,
                aad,
            },
        )
        .map_err(|_| VaultError::EncryptionFailed)?;

    Ok((nonce, ciphertext))
}

fn decrypt(
    key: &[u8; KEY_LEN],
    nonce: &[u8; NONCE_LEN],
    ciphertext: &[u8],
    aad: &[u8],
) -> Result<Vec<u8>, VaultError> {
    let cipher =
        XChaCha20Poly1305::new(&Key::try_from(key.as_slice()).expect("key length is fixed"));

    cipher
        .decrypt(
            XNonce::from_slice(nonce),
            Payload {
                msg: ciphertext,
                aad,
            },
        )
        .map_err(|_| VaultError::UnlockFailed)
}

fn fill_random(dest: &mut [u8]) -> Result<(), VaultError> {
    getrandom::fill(dest).map_err(|_| VaultError::RandomFailed)
}

fn validate_kdf_params(kdf: &KdfParams) -> Result<(), VaultError> {
    let valid = (8_192..=1_048_576).contains(&kdf.m_cost_kib)
        && (1..=10).contains(&kdf.t_cost)
        && (1..=16).contains(&kdf.p_cost);

    if valid {
        Ok(())
    } else {
        Err(VaultError::InvalidVault)
    }
}

fn decode(value: &str) -> Result<Vec<u8>, VaultError> {
    STANDARD.decode(value).map_err(|_| VaultError::InvalidVault)
}

fn decode_exact<const N: usize>(value: &str) -> Result<[u8; N], VaultError> {
    let decoded = decode(value)?;

    decoded.try_into().map_err(|_| VaultError::InvalidVault)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample_data() -> VaultData {
        VaultData {
            entries: vec![VaultEntry {
                id: "entry-1".to_string(),
                title: "Example".to_string(),
                username: "limon".to_string(),
                password: "super-secret-password".to_string(),
                url: "https://example.com".to_string(),
                notes: String::new(),
                category: String::new(),
                favourite: false,
                totp_secret: String::new(),
                created_at: 1,
                updated_at: 1,
            }],
        }
    }

    #[test]
    fn creates_and_unlocks_vault() {
        let data = sample_data();
        let vault = create_vault("correct horse battery staple", &data).unwrap();
        let unlocked = unlock_vault("correct horse battery staple", &vault).unwrap();

        assert_eq!(unlocked, data);
        assert!(!vault.contains("super-secret-password"));
    }

    #[test]
    fn rejects_wrong_password() {
        let vault = create_vault("correct password", &sample_data()).unwrap();

        assert!(unlock_vault("wrong password", &vault).is_err());
    }

    #[test]
    fn rejects_tampered_vault() {
        let vault = create_vault("correct password", &sample_data()).unwrap();
        let tampered = vault.replacen("\"version\": 1", "\"version\": 2", 1);

        assert!(unlock_vault("correct password", &tampered).is_err());
    }
    #[test]
    fn auth_key_is_deterministic_and_email_bound() {
        let a = derive_auth_key("Limon@Example.com", "master password").unwrap();
        let b = derive_auth_key("limon@example.com", "master password").unwrap();
        let c = derive_auth_key("other@example.com", "master password").unwrap();
        assert_eq!(a, b);
        assert_ne!(a, c);
        assert_eq!(a.len(), 64);
    }
}
