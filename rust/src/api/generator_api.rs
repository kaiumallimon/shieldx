//! Secure password generation. Randomness comes from the OS via
//! getrandom; indices are picked with rejection sampling so there
//! is no modulo bias.

const LOWER: &[u8] = b"abcdefghijklmnopqrstuvwxyz";
const UPPER: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ";
const DIGITS: &[u8] = b"0123456789";
const SYMBOLS: &[u8] = b"!@#$%^&*()-_=+[]{};:,.<>?";

fn random_index(len: usize) -> Result<usize, String> {
    // Rejection sampling: discard bytes in the biased tail.
    let limit = 256 - (256 % len);
    loop {
        let mut byte = [0u8; 1];
        getrandom::fill(&mut byte).map_err(|_| "random source failed".to_string())?;
        let value = byte[0] as usize;
        if value < limit {
            return Ok(value % len);
        }
    }
}

fn pick(set: &[u8]) -> Result<char, String> {
    Ok(set[random_index(set.len())?] as char)
}

/// Generate a password. Length is clamped to 4..=128. At least one
/// character class must be enabled; every enabled class appears at
/// least once when the length allows it.
pub fn generate_password(
    length: u32,
    lowercase: bool,
    uppercase: bool,
    numbers: bool,
    symbols: bool,
) -> Result<String, String> {
    let mut sets: Vec<&[u8]> = Vec::new();
    if lowercase { sets.push(LOWER); }
    if uppercase { sets.push(UPPER); }
    if numbers { sets.push(DIGITS); }
    if symbols { sets.push(SYMBOLS); }
    if sets.is_empty() {
        return Err("enable at least one character type".to_string());
    }
    let length = length.clamp(4, 128) as usize;
    let pool: Vec<u8> = sets.iter().flat_map(|set| set.iter().copied()).collect();

    let mut chars: Vec<char> = Vec::with_capacity(length);
    // Guarantee one of each enabled class first.
    for set in &sets {
        if chars.len() < length {
            chars.push(pick(set)?);
        }
    }
    while chars.len() < length {
        chars.push(pick(&pool)?);
    }
    // Fisher-Yates shuffle so guaranteed chars are not up front.
    for i in (1..chars.len()).rev() {
        let j = random_index(i + 1)?;
        chars.swap(i, j);
    }
    Ok(chars.into_iter().collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn respects_length_and_classes() {
        let password = generate_password(20, true, true, true, true).unwrap();
        assert_eq!(password.chars().count(), 20);
        assert!(password.chars().any(|c| c.is_ascii_lowercase()));
        assert!(password.chars().any(|c| c.is_ascii_uppercase()));
        assert!(password.chars().any(|c| c.is_ascii_digit()));
        assert!(password.chars().any(|c| !c.is_ascii_alphanumeric()));
    }

    #[test]
    fn rejects_no_classes() {
        assert!(generate_password(16, false, false, false, false).is_err());
    }
}
