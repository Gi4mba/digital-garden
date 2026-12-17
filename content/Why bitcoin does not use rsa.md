---
title: RSA(I) - 2. Is AI capable of breaking cryptography?
description: Why a break in RSA would not reach Bitcoin and the open question about AI that stays.
image: img/rsa-2-no-rsa-in-bitcoin.webp
date: 2026-12-03
tags: cryptography
---
### TL;DR

[[Why bitcoin does not use rsa#Cryptography is a one-way door|Cryptography is a one-way function family]]. Bitcoin never used RSA. It authorizes spending with ECDSA and, since Taproot, with Schnorr signatures (BIP-340), both on a curve called **secp256k1**.
[[Why bitcoin does not use rsa#Why the keys differ in size|RSA and ECDSA differ in key size]] due to their structure. ECDSA and Schnorr share [[Why bitcoin does not use rsa#One weak point, two signature schemes|the same hard problem]] with different proofs. [[Why bitcoin does not use rsa#What stays open|Is AI finding patterns]] that researchers have ignored for decades?

> [!status] Status as of 3 December 2026.

---

Why does Bitcoin not use RSA? If someone found a fast way to break RSA, would Bitcoin fall with it? The answer says something useful about how cryptography earns trust.

### Cryptography is a one-way door

Both systems depend on **one-way operations**: easy to perform, hard to undo.

- **RSA** — multiplying two primes of about 309 digits each is instant. The result has 617 digits (that is RSA-2048). Recovering the two primes from it is **factoring**, and it is the hard part.
- **Elliptic curves** — repeating a curve operation a secret number of times is fast. Finding that number from the result is the hard part.

Nobody has proved that either operation is impossible to reverse. "Hard" is an assumption that has survived scrutiny so far.

---

### Why the keys differ in size

At the same strength, a 256-bit curve key matches a 3072-bit RSA modulus, according to NIST guidance. The gap comes from the cost of the best known attack, which decides how big a key must be.$^2$

Strength, also called **attack complexity**, is measured as the attacker's work, written as a power of two: "128-bit security" means about 2^128 operations.

- **On curves** — the best generic attack costs about the square root of the group size. For a 256-bit group that is 2^128 steps.$^2$
- **On RSA** — factoring has a better attack method: the number field sieve. It runs in sub-exponential time by searching for **smooth numbers**, which are numbers made of small primes. It exploits structure in the problem, so RSA needs a much larger number to reach the same 2^128.$^3$

Structure is what decides strength. RSA numbers have a pattern that a clever method can use. Curves like secp256k1 do not.

---

### One weak point, two signature schemes

ECDSA and Schnorr share the same hard problem, so a break of it would hit both. They differ in how well the reasoning is established. BIP-340 argues that Schnorr is provably secure, in a standard idealized model, as long as the curve problem stays hard. The best known proofs for ECDSA need stronger assumptions.$^1$

A quantum computer running **Shor's algorithm** would break both RSA and curve signatures. That is a separate threat from a classical shortcut, with published resource estimates and a migration plan under discussion.

---

### What stays open

The safety of curve signatures rests on one fact: many experts looked for structure and found none. That is evidence, not proof.

"*If such a pattern exists, could a machine find what human researchers missed for decades?*"

What AI has actually found so far, and which threats to Bitcoin are known or unknown, is covered in the two related notes below.

> [!related] Related notes
> - [[What AI has found in cryptography]]
> - [[Known and unknown threats to Bitcoin]]

> [!sources] Sources
> 1. BIP-340, Schnorr signatures for secp256k1: https://github.com/bitcoin/bips/blob/master/bip-0340.mediawiki
> 2. Elliptic-curve cryptography, key size comparison citing NIST SP 800-57: https://en.wikipedia.org/wiki/Elliptic-curve_cryptography
> 3. General number field sieve: https://en.wikipedia.org/wiki/General_number_field_sieve
