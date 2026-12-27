//! Secure password generation. Randomness comes from the OS via
//! getrandom; indices are picked with rejection sampling so there
//! is no modulo bias.

const LOWER_STR: &str = "abcdefghijklmnopqrstuvwxyz";
const LOWER: &[u8] = b"abcdefghijklmnopqrstuvwxyz";
const UPPER_STR: &str = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";
const UPPER: &[u8] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZ";
const DIGITS: &[u8] = b"0123456789";
const SYMBOLS: &[u8] = b"!@#$%^&*()-_=+[]{};:,.<>?";

fn random_index(len: usize) -> Result<usize, String> {
    // Rejection sampling over u16 so large pools (wordlist) work too.
    let limit = 65536 - (65536 % len);
    loop {
        let mut bytes = [0u8; 2];
        getrandom::fill(&mut bytes).map_err(|_| "random source failed".to_string())?;
        let value = u16::from_le_bytes(bytes) as usize;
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
    if lowercase {
        sets.push(LOWER);
    }
    if uppercase {
        sets.push(UPPER);
    }
    if numbers {
        sets.push(DIGITS);
    }
    if symbols {
        sets.push(SYMBOLS);
    }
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

const AMBIGUOUS: &str = "0O1lI";

fn filter_ambiguous(set: &str, exclude: bool) -> String {
    if exclude {
        set.chars().filter(|c| !AMBIGUOUS.contains(*c)).collect()
    } else {
        set.to_string()
    }
}

pub fn generate_password_ext(
    length: u32,
    lowercase: bool,
    uppercase: bool,
    numbers: bool,
    symbols: bool,
    exclude_ambiguous: bool,
    avoid_repeats: bool,
) -> Result<String, String> {
    let mut sets: Vec<String> = Vec::new();
    if lowercase {
        sets.push(filter_ambiguous(LOWER_STR, exclude_ambiguous));
    }
    if uppercase {
        sets.push(filter_ambiguous(UPPER_STR, exclude_ambiguous));
    }
    if numbers {
        sets.push(filter_ambiguous("0123456789", exclude_ambiguous));
    }
    if symbols {
        sets.push(String::from_utf8_lossy(SYMBOLS).into_owned());
    }
    if sets.is_empty() {
        return Err("At least one character type must be enabled".to_string());
    }
    let pool: Vec<char> = sets.concat().chars().collect();
    let mut length = length.clamp(4, 128) as usize;
    if avoid_repeats {
        length = length.min(pool.len());
    }
    let mut chars: Vec<char> = Vec::with_capacity(length);
    for set in &sets {
        let set_chars: Vec<char> = set.chars().collect();
        let c = set_chars[random_index(set_chars.len())?];
        if !avoid_repeats || !chars.contains(&c) {
            chars.push(c);
        }
    }
    while chars.len() < length {
        let c = pool[random_index(pool.len())?];
        if avoid_repeats && chars.contains(&c) {
            continue;
        }
        chars.push(c);
    }
    for i in (1..chars.len()).rev() {
        let j = random_index(i + 1)?;
        chars.swap(i, j);
    }
    Ok(chars.into_iter().collect())
}

const WORDS: &[&str] = &[
    "apple",
    "river",
    "mountain",
    "silver",
    "window",
    "garden",
    "planet",
    "bridge",
    "ocean",
    "forest",
    "winter",
    "summer",
    "autumn",
    "spring",
    "thunder",
    "lightning",
    "rainbow",
    "crystal",
    "diamond",
    "emerald",
    "ruby",
    "sapphire",
    "copper",
    "bronze",
    "iron",
    "steel",
    "marble",
    "granite",
    "velvet",
    "cotton",
    "silk",
    "leather",
    "wooden",
    "golden",
    "harbor",
    "island",
    "desert",
    "valley",
    "canyon",
    "glacier",
    "volcano",
    "meadow",
    "prairie",
    "tundra",
    "lagoon",
    "waterfall",
    "cliff",
    "cave",
    "tunnel",
    "castle",
    "tower",
    "cottage",
    "cabin",
    "palace",
    "temple",
    "market",
    "village",
    "city",
    "anchor",
    "sailor",
    "captain",
    "compass",
    "lantern",
    "candle",
    "mirror",
    "clock",
    "key",
    "chain",
    "lock",
    "shield",
    "arrow",
    "sword",
    "crown",
    "jewel",
    "treasure",
    "map",
    "book",
    "page",
    "letter",
    "story",
    "poem",
    "song",
    "music",
    "guitar",
    "piano",
    "violin",
    "drum",
    "trumpet",
    "flute",
    "artist",
    "painter",
    "dancer",
    "singer",
    "writer",
    "reader",
    "teacher",
    "student",
    "doctor",
    "farmer",
    "baker",
    "hunter",
    "fisher",
    "gardener",
    "builder",
    "butcher",
    "tailor",
    "merchant",
    "banker",
    "lawyer",
    "judge",
    "soldier",
    "guard",
    "king",
    "queen",
    "prince",
    "princess",
    "knight",
    "wizard",
    "dragon",
    "unicorn",
    "phoenix",
    "griffin",
    "tiger",
    "lion",
    "elephant",
    "giraffe",
    "zebra",
    "panda",
    "koala",
    "kangaroo",
    "penguin",
    "eagle",
    "owl",
    "falcon",
    "hawk",
    "raven",
    "sparrow",
    "robin",
    "finch",
    "crane",
    "whale",
    "dolphin",
    "shark",
    "turtle",
    "octopus",
    "jellyfish",
    "seahorse",
    "starfish",
    "crab",
    "butterfly",
    "bee",
    "ant",
    "spider",
    "ladybug",
    "dragonfly",
    "firefly",
    "cricket",
    "grasshopper",
    "rose",
    "tulip",
    "daisy",
    "sunflower",
    "lavender",
    "orchid",
    "jasmine",
    "violet",
    "lilac",
    "oak",
    "pine",
    "maple",
    "birch",
    "cedar",
    "willow",
    "bamboo",
    "palm",
    "fern",
    "moss",
    "banana",
    "orange",
    "grape",
    "lemon",
    "mango",
    "peach",
    "pear",
    "plum",
    "cherry",
    "melon",
    "berry",
    "kiwi",
    "fig",
    "date",
    "olive",
    "almond",
    "walnut",
    "hazel",
    "chestnut",
    "coffee",
    "tea",
    "cocoa",
    "milk",
    "honey",
    "sugar",
    "salt",
    "pepper",
    "ginger",
    "cinnamon",
    "vanilla",
    "basil",
    "mint",
    "rosemary",
    "thyme",
    "sage",
    "parsley",
    "dill",
    "fennel",
    "morning",
    "evening",
    "midnight",
    "dawn",
    "dusk",
    "twilight",
    "sunrise",
    "sunset",
    "moonlight",
    "starlight",
    "cloud",
    "rain",
    "snow",
    "storm",
    "breeze",
    "frost",
    "dew",
    "mist",
    "fog",
    "hail",
    "fire",
    "flame",
    "ember",
    "ash",
    "smoke",
    "spark",
    "blaze",
    "inferno",
    "torch",
    "bonfire",
    "earth",
    "stone",
    "rock",
    "pebble",
    "sand",
    "dust",
    "clay",
    "mud",
    "gravel",
    "boulder",
    "wave",
    "tide",
    "current",
    "stream",
    "brook",
    "lake",
    "pond",
    "pool",
    "well",
    "north",
    "south",
    "east",
    "west",
    "central",
    "upper",
    "lower",
    "inner",
    "outer",
    "distant",
    "happy",
    "gentle",
    "brave",
    "clever",
    "honest",
    "loyal",
    "proud",
    "calm",
    "eager",
    "merry",
    "bright",
    "dark",
    "light",
    "shadow",
    "glow",
    "shine",
    "sparkle",
    "gleam",
    "radiant",
    "vivid",
    "swift",
    "slow",
    "steady",
    "rapid",
    "sudden",
    "gradual",
    "instant",
    "eternal",
    "ancient",
    "modern",
    "young",
    "old",
    "new",
    "fresh",
    "stale",
    "ripe",
    "raw",
    "cooked",
    "frozen",
    "melted",
    "big",
    "small",
    "tall",
    "short",
    "wide",
    "narrow",
    "deep",
    "shallow",
    "thick",
    "thin",
    "hard",
    "soft",
    "rough",
    "smooth",
    "sharp",
    "blunt",
    "heavy",
    "strong",
    "weak",
    "sweet",
    "sour",
    "bitter",
    "salty",
    "spicy",
    "mild",
    "rich",
    "plain",
    "fancy",
    "simple",
    "red",
    "blue",
    "green",
    "yellow",
    "purple",
    "pink",
    "brown",
    "black",
    "white",
    "gray",
    "gold",
    "ivory",
    "beige",
    "turquoise",
    "coral",
    "one",
    "two",
    "three",
    "four",
    "five",
    "six",
    "seven",
    "eight",
    "nine",
    "ten",
    "first",
    "second",
    "third",
    "final",
    "single",
    "double",
    "triple",
    "half",
    "whole",
    "part",
    "alpha",
    "beta",
    "gamma",
    "delta",
    "omega",
    "sigma",
    "theta",
    "lambda",
    "kappa",
    "zeta",
    "vector",
    "matrix",
    "quantum",
    "photon",
    "neutron",
    "proton",
    "electron",
    "atom",
    "molecule",
    "cell",
    "orbit",
    "comet",
    "asteroid",
    "meteor",
    "galaxy",
    "nebula",
    "cosmos",
    "lunar",
    "solar",
    "stellar",
    "rocket",
    "satellite",
    "telescope",
    "microscope",
    "camera",
    "computer",
    "keyboard",
    "monitor",
    "printer",
    "scanner",
    "bicycle",
    "motorcycle",
    "airplane",
    "helicopter",
    "train",
    "ship",
    "boat",
    "canoe",
    "kayak",
    "highway",
    "railway",
    "airport",
    "station",
    "lighthouse",
    "beacon",
    "signal",
    "hammer",
    "wrench",
    "screwdriver",
    "pliers",
    "drill",
    "saw",
    "axe",
    "shovel",
    "rake",
    "needle",
    "thread",
    "button",
    "zipper",
    "pocket",
    "collar",
    "sleeve",
    "glove",
    "hat",
    "scarf",
    "table",
    "chair",
    "desk",
    "shelf",
    "drawer",
    "cabinet",
    "closet",
    "door",
    "stair",
    "kitchen",
    "bedroom",
    "bathroom",
    "garage",
    "attic",
    "basement",
    "balcony",
    "terrace",
    "porch",
];

pub fn generate_passphrase(
    word_count: u32,
    separator: String,
    capitalize: bool,
    include_number: bool,
) -> Result<String, String> {
    let count = word_count.clamp(3, 12) as usize;
    let mut parts: Vec<String> = Vec::with_capacity(count);
    for _ in 0..count {
        let mut word = WORDS[random_index(WORDS.len())?].to_string();
        if capitalize {
            let mut cs = word.chars();
            if let Some(first) = cs.next() {
                word = first.to_uppercase().collect::<String>() + cs.as_str();
            }
        }
        parts.push(word);
    }
    if include_number {
        let pos = random_index(parts.len())?;
        let digit = random_index(10)?;
        parts[pos] = format!("{}{}", parts[pos], digit);
    }
    Ok(parts.join(&separator))
}

pub fn generate_pin(length: u32) -> Result<String, String> {
    let length = length.clamp(4, 12) as usize;
    let mut pin = String::with_capacity(length);
    for _ in 0..length {
        pin.push(char::from_digit(random_index(10)? as u32, 10).unwrap());
    }
    Ok(pin)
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
