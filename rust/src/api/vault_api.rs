use std::fs;
use std::path::Path;
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};

use crate::totp;
use crate::vault::{
    create_vault_session, derive_auth_key as derive_auth_key_core, unlock_vault_session,
    validate_vault_json, UnlockedVault, VaultData, VaultEntry,
};

static SESSION: Mutex<Option<UnlockedVault>> = Mutex::new(None);

#[derive(Clone, Debug)]
pub struct EntrySummary {
    pub id: String,
    pub title: String,
    pub username: String,
    pub url: String,
    pub category: String,
    pub favourite: bool,
    pub has_totp: bool,
    pub has_password: bool,
    pub updated_at: i64,
}

#[derive(Clone, Debug)]
pub struct EntryDetails {
    pub id: String,
    pub title: String,
    pub username: String,
    pub password: String,
    pub url: String,
    pub notes: String,
    pub category: String,
    pub favourite: bool,
    pub totp_secret: String,
    pub created_at: i64,
    pub updated_at: i64,
}

impl From<&VaultEntry> for EntrySummary {
    fn from(entry: &VaultEntry) -> Self {
        Self {
            id: entry.id.clone(),
            title: entry.title.clone(),
            username: entry.username.clone(),
            url: entry.url.clone(),
            category: entry.category.clone(),
            favourite: entry.favourite,
            has_totp: !entry.totp_secret.is_empty(),
            has_password: !entry.password.is_empty(),
            updated_at: entry.updated_at,
        }
    }
}

impl From<&VaultEntry> for EntryDetails {
    fn from(entry: &VaultEntry) -> Self {
        Self {
            id: entry.id.clone(),
            title: entry.title.clone(),
            username: entry.username.clone(),
            password: entry.password.clone(),
            url: entry.url.clone(),
            notes: entry.notes.clone(),
            category: entry.category.clone(),
            favourite: entry.favourite,
            totp_secret: entry.totp_secret.clone(),
            created_at: entry.created_at,
            updated_at: entry.updated_at,
        }
    }
}

/// Hex auth key for sync login/register. The master password itself
/// never leaves the device.
pub fn derive_auth_key(email: String, master_password: String) -> Result<String, String> {
    derive_auth_key_core(&email, &master_password).map_err(|e| e.to_string())
}

pub fn validate_vault_file(path: String) -> bool {
    fs::read_to_string(&path)
        .map(|json| validate_vault_json(&json))
        .unwrap_or(false)
}

pub fn vault_exists(path: String) -> bool {
    Path::new(&path).is_file()
}

pub fn create_vault(path: String, master_password: String) -> Result<(), String> {
    if vault_exists(path.clone()) {
        return Err("A vault already exists at this location".to_string());
    }

    let (vault_json, session) = create_vault_session(&master_password, VaultData::default())
        .map_err(|error| error.to_string())?;

    write_vault_file(&path, &vault_json)?;
    *lock_session()? = Some(session);
    Ok(())
}

pub fn unlock_vault(path: String, master_password: String) -> Result<(), String> {
    let vault_json =
        fs::read_to_string(&path).map_err(|_| "Could not read the vault file".to_string())?;

    let session =
        unlock_vault_session(&master_password, &vault_json).map_err(|error| error.to_string())?;

    *lock_session()? = Some(session);
    Ok(())
}

pub fn lock_vault() {
    if let Ok(mut session) = SESSION.lock() {
        *session = None;
    }
}

pub fn is_unlocked() -> bool {
    SESSION
        .lock()
        .map(|session| session.is_some())
        .unwrap_or(false)
}

pub fn list_entries() -> Result<Vec<EntrySummary>, String> {
    let session = lock_session()?;
    let vault = session.as_ref().ok_or_else(locked_error)?;

    Ok(vault.data.entries.iter().map(EntrySummary::from).collect())
}

pub fn get_entry(id: String) -> Result<EntryDetails, String> {
    let session = lock_session()?;
    let vault = session.as_ref().ok_or_else(locked_error)?;

    vault
        .data
        .entries
        .iter()
        .find(|entry| entry.id == id)
        .map(EntryDetails::from)
        .ok_or_else(|| "Entry not found".to_string())
}

pub fn add_entry(
    path: String,
    title: String,
    username: String,
    password: String,
    url: String,
    notes: String,
    category: String,
    favourite: bool,
    totp_secret: String,
) -> Result<EntryDetails, String> {
    if title.trim().is_empty() {
        return Err("Title is required".to_string());
    }
    let totp_secret = totp::validate_secret(&totp_secret)?;

    let now = now_seconds();
    let entry = VaultEntry {
        id: generate_id()?,
        title: title.trim().to_string(),
        username,
        password,
        url,
        notes,
        category: category.trim().to_string(),
        favourite,
        totp_secret,
        created_at: now,
        updated_at: now,
    };

    let details = EntryDetails::from(&entry);

    let mut session = lock_session()?;
    let vault = session.as_mut().ok_or_else(locked_error)?;
    vault.data.entries.push(entry);

    let vault_json = vault.save().map_err(|error| error.to_string())?;
    write_vault_file(&path, &vault_json)?;

    Ok(details)
}

pub fn update_entry(
    path: String,
    id: String,
    title: String,
    username: String,
    password: String,
    url: String,
    notes: String,
    category: String,
    favourite: bool,
    totp_secret: String,
) -> Result<EntryDetails, String> {
    if title.trim().is_empty() {
        return Err("Title is required".to_string());
    }
    let totp_secret = totp::validate_secret(&totp_secret)?;
    let mut session = lock_session()?;
    let vault = session.as_mut().ok_or_else(locked_error)?;
    let entry = vault
        .data
        .entries
        .iter_mut()
        .find(|entry| entry.id == id)
        .ok_or_else(|| "Entry not found".to_string())?;
    entry.title = title.trim().to_string();
    entry.username = username;
    entry.password = password;
    entry.url = url;
    entry.notes = notes;
    entry.category = category.trim().to_string();
    entry.favourite = favourite;
    entry.totp_secret = totp_secret;
    entry.updated_at = now_seconds();
    let details = EntryDetails::from(&*entry);
    let vault_json = vault.save().map_err(|error| error.to_string())?;
    write_vault_file(&path, &vault_json)?;
    Ok(details)
}

#[derive(Clone, Debug)]
pub struct TotpCode {
    pub code: String,
    pub seconds_remaining: u32,
}

pub fn totp_code(id: String) -> Result<TotpCode, String> {
    let session = lock_session()?;
    let vault = session.as_ref().ok_or_else(locked_error)?;
    let entry = vault
        .data
        .entries
        .iter()
        .find(|entry| entry.id == id)
        .ok_or_else(|| "Entry not found".to_string())?;
    if entry.totp_secret.is_empty() {
        return Err("This entry has no 2FA secret".to_string());
    }
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map_err(|_| "System clock is before the Unix epoch".to_string())?
        .as_secs();
    let (code, seconds_remaining) = totp::totp_now(&entry.totp_secret, now)?;
    Ok(TotpCode {
        code,
        seconds_remaining,
    })
}

pub fn set_favourite(path: String, id: String, favourite: bool) -> Result<EntryDetails, String> {
    let mut session = lock_session()?;
    let vault = session.as_mut().ok_or_else(locked_error)?;
    let entry = vault
        .data
        .entries
        .iter_mut()
        .find(|entry| entry.id == id)
        .ok_or_else(|| "Entry not found".to_string())?;
    entry.favourite = favourite;
    let details = EntryDetails::from(&*entry);
    let vault_json = vault.save().map_err(|error| error.to_string())?;
    write_vault_file(&path, &vault_json)?;
    Ok(details)
}

pub fn delete_entry(path: String, id: String) -> Result<(), String> {
    let mut session = lock_session()?;
    let vault = session.as_mut().ok_or_else(locked_error)?;

    let original_len = vault.data.entries.len();
    vault.data.entries.retain(|entry| entry.id != id);

    if vault.data.entries.len() == original_len {
        return Err("Entry not found".to_string());
    }

    let vault_json = vault.save().map_err(|error| error.to_string())?;
    write_vault_file(&path, &vault_json)
}

fn lock_session() -> Result<std::sync::MutexGuard<'static, Option<UnlockedVault>>, String> {
    SESSION
        .lock()
        .map_err(|_| "Vault session is unavailable".to_string())
}

fn locked_error() -> String {
    "Vault is locked".to_string()
}

fn write_vault_file(path: &str, contents: &str) -> Result<(), String> {
    let target = Path::new(path);

    if let Some(parent) = target.parent() {
        if !parent.as_os_str().is_empty() {
            fs::create_dir_all(parent)
                .map_err(|_| "Could not create the vault folder".to_string())?;
        }
    }

    let temporary = target.with_extension("tmp");
    fs::write(&temporary, contents).map_err(|_| "Could not write the vault file".to_string())?;
    fs::rename(&temporary, target).map_err(|_| "Could not save the vault file".to_string())
}

fn generate_id() -> Result<String, String> {
    let mut bytes = [0u8; 16];
    getrandom::fill(&mut bytes).map_err(|_| "Secure random generation failed".to_string())?;

    Ok(bytes.iter().map(|byte| format!("{byte:02x}")).collect())
}

fn now_seconds() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .map(|duration| duration.as_secs() as i64)
        .unwrap_or(0)
}

pub fn change_master_password(
    path: String,
    current_password: String,
    new_password: String,
) -> Result<(), String> {
    let mut guard = SESSION.lock().map_err(|_| "session poisoned".to_string())?;
    let session = guard.as_mut().ok_or("vault is locked")?;
    session
        .change_master_password(&current_password, &new_password)
        .map_err(|e| e.to_string())?;
    let json = session.save().map_err(|e| e.to_string())?;
    write_vault_file(&path, &json)
}
