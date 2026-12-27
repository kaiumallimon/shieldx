//! RFC 4226 HOTP / RFC 6238 TOTP with a self-contained SHA-1 + HMAC
//! implementation, so no extra crates are needed.

const PERIOD: u64 = 30;
const DIGITS: u32 = 6;

pub(crate) fn normalize_secret(secret: &str) -> String {
    secret
        .chars()
        .filter(|c| !c.is_whitespace() && *c != '-')
        .collect::<String>()
        .to_ascii_uppercase()
}

/// Decode an RFC 4648 base32 string (padding optional).
pub(crate) fn base32_decode(input: &str) -> Result<Vec<u8>, String> {
    let normalized = normalize_secret(input);
    let mut bits: u32 = 0;
    let mut bit_count: u32 = 0;
    let mut output = Vec::new();
    for ch in normalized.chars() {
        if ch == '=' {
            break;
        }
        let value = match ch {
            'A'..='Z' => ch as u32 - 'A' as u32,
            '2'..='7' => ch as u32 - '2' as u32 + 26,
            _ => return Err(format!("Invalid character in 2FA secret: {ch}")),
        };
        bits = (bits << 5) | value;
        bit_count += 5;
        if bit_count >= 8 {
            bit_count -= 8;
            output.push((bits >> bit_count) as u8);
        }
    }
    if output.is_empty() {
        return Err("2FA secret is empty".to_string());
    }
    Ok(output)
}

pub(crate) fn validate_secret(secret: &str) -> Result<String, String> {
    let normalized = normalize_secret(secret);
    if normalized.is_empty() {
        return Ok(String::new());
    }
    base32_decode(&normalized)
        .map_err(|_| "2FA secret is not a valid base32 secret".to_string())?;
    Ok(normalized)
}

fn sha1(input: &[u8]) -> [u8; 20] {
    let mut h: [u32; 5] = [0x67452301, 0xEFCDAB89, 0x98BADCFE, 0x10325476, 0xC3D2E1F0];
    let bit_len = (input.len() as u64) * 8;
    let mut message = input.to_vec();
    message.push(0x80);
    while message.len() % 64 != 56 {
        message.push(0);
    }
    message.extend_from_slice(&bit_len.to_be_bytes());

    for chunk in message.chunks_exact(64) {
        let mut w = [0u32; 80];
        for i in 0..16 {
            w[i] = u32::from_be_bytes([
                chunk[i * 4],
                chunk[i * 4 + 1],
                chunk[i * 4 + 2],
                chunk[i * 4 + 3],
            ]);
        }
        for i in 16..80 {
            w[i] = (w[i - 3] ^ w[i - 8] ^ w[i - 14] ^ w[i - 16]).rotate_left(1);
        }
        let (mut a, mut b, mut c, mut d, mut e) = (h[0], h[1], h[2], h[3], h[4]);
        for (i, &word) in w.iter().enumerate() {
            let (f, k) = match i {
                0..=19 => ((b & c) | ((!b) & d), 0x5A827999u32),
                20..=39 => (b ^ c ^ d, 0x6ED9EBA1),
                40..=59 => ((b & c) | (b & d) | (c & d), 0x8F1BBCDC),
                _ => (b ^ c ^ d, 0xCA62C1D6),
            };
            let temp = a
                .rotate_left(5)
                .wrapping_add(f)
                .wrapping_add(e)
                .wrapping_add(k)
                .wrapping_add(word);
            e = d;
            d = c;
            c = b.rotate_left(30);
            b = a;
            a = temp;
        }
        h[0] = h[0].wrapping_add(a);
        h[1] = h[1].wrapping_add(b);
        h[2] = h[2].wrapping_add(c);
        h[3] = h[3].wrapping_add(d);
        h[4] = h[4].wrapping_add(e);
    }

    let mut digest = [0u8; 20];
    for (i, value) in h.iter().enumerate() {
        digest[i * 4..i * 4 + 4].copy_from_slice(&value.to_be_bytes());
    }
    digest
}

fn hmac_sha1(key: &[u8], message: &[u8]) -> [u8; 20] {
    let mut key_block = [0u8; 64];
    if key.len() > 64 {
        key_block[..20].copy_from_slice(&sha1(key));
    } else {
        key_block[..key.len()].copy_from_slice(key);
    }
    let inner: Vec<u8> = key_block
        .iter()
        .map(|b| b ^ 0x36)
        .chain(message.iter().copied())
        .collect();
    let inner_hash = sha1(&inner);
    let outer: Vec<u8> = key_block
        .iter()
        .map(|b| b ^ 0x5c)
        .chain(inner_hash.iter().copied())
        .collect();
    sha1(&outer)
}

fn hotp(secret_bytes: &[u8], counter: u64, digits: u32) -> String {
    let hash = hmac_sha1(secret_bytes, &counter.to_be_bytes());
    let offset = (hash[19] & 0x0f) as usize;
    let binary = ((hash[offset] as u32 & 0x7f) << 24)
        | ((hash[offset + 1] as u32) << 16)
        | ((hash[offset + 2] as u32) << 8)
        | (hash[offset + 3] as u32);
    let code = binary % 10u32.pow(digits);
    format!("{code:0width$}", width = digits as usize)
}

/// Returns (code, seconds remaining in the current 30s window).
pub(crate) fn totp_now(secret: &str, unix_seconds: u64) -> Result<(String, u32), String> {
    let secret_bytes = base32_decode(secret)?;
    let counter = unix_seconds / PERIOD;
    let remaining = (PERIOD - (unix_seconds % PERIOD)) as u32;
    Ok((hotp(&secret_bytes, counter, DIGITS), remaining))
}

#[cfg(test)]
mod tests {
    use super::*;

    // RFC 6238 Appendix B SHA-1 vectors. Secret ASCII "12345678901234567890",
    // base32 GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ. 8-digit values shown;
    // 6-digit is the last six.
    const RFC6238_PUBLIC_TEST_VECTOR: &str = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ";

    #[test]
    fn rfc6238_vectors() {
        let cases = [
            (59u64, "287082"),
            (1111111109, "081804"),
            (1111111111, "050471"),
            (1234567890, "005924"),
            (2000000000, "279037"),
            (20000000000, "353130"),
        ];
        for (time, expected) in cases {
            let (code, _) = totp_now(RFC6238_PUBLIC_TEST_VECTOR, time).unwrap();
            assert_eq!(code, expected, "T={time}");
        }
    }

    #[test]
    fn seconds_remaining_counts_down() {
        assert_eq!(totp_now(RFC6238_PUBLIC_TEST_VECTOR, 59).unwrap().1, 1);
        assert_eq!(totp_now(RFC6238_PUBLIC_TEST_VECTOR, 60).unwrap().1, 30);
        assert_eq!(totp_now(RFC6238_PUBLIC_TEST_VECTOR, 61).unwrap().1, 29);
    }

    #[test]
    fn base32_round_trip_and_validation() {
        assert_eq!(base32_decode(RFC6238_PUBLIC_TEST_VECTOR).unwrap(), b"12345678901234567890");
        assert!(validate_secret("not!base32").is_err());
        assert_eq!(validate_secret("  ").unwrap(), "");
        assert_eq!(
            validate_secret("gezd gnbv-gy3t qojq").unwrap(),
            "GEZDGNBVGY3TQOJQ"
        );
    }
}
