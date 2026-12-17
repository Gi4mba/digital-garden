---
title: RSA(I) - 3. Is AI capable of breaking cryptography?
description: One threat to Bitcoin's signatures has an estimate and a plan, the other has neither.
image: img/rsa-3-threats.webp
date: 2026-12-03
tags: cryptography
---
### TL;DR

What [[Known and unknown threats to Bitcoin#The known threat Shor's algorithm|Google found in March 2026]] is a resource estimate to accomplish a successful attack on a curve-based cryptography. Bitcoin is already [[Known and unknown threats to Bitcoin#Bitcoin's first step|moving its first steps]], highlighting the path of a soft fork. [[Known and unknown threats to Bitcoin#The unknown threat|The unknown threat]] points to the erosion of the margin needed to break cryptography.
[[Known and unknown threats to Bitcoin#What would change the picture|What would change the picture]] if AI could [[Known and unknown threats to Bitcoin#The question|find structures humans have not]]?

> [!status] Status as of 3 December 2026.

---

Bitcoin's signatures face one recognized threat, with an estimate and a migration plan, and another that has none of these. I put them side by side because the difference between them is relevant.

### The known threat: Shor's algorithm

A large quantum computer running **Shor's algorithm** would recover private keys from public keys for both ECDSA and Schnorr. Hash functions such as SHA-256 are not broken by it.$^4$

In March 2026, Google researchers estimated that breaking a 256-bit curve needs fewer than 1,200 logical qubits, which on the assumed hardware means fewer than half a million physical ones, running for minutes.$^1$ This is a **resource estimate, not a forecast**: the paper gives no date and does not claim such a machine exists. NIST guidance, which does not bind Bitcoin, deprecates RSA and ECDSA after 2030 and disallows them after 2035.$^2$

---

### Bitcoin's first step

BIP-360 proposes a new output type, P2MR. It is still a draft. It removes Taproot's key-path spend: no elliptic curve public key sits on the chain waiting. It does not yet add quantum-safe signatures (left to a later proposal), nor cover a key exposed while a transaction waits for confirmation. It also does not fix outputs that already exist.$^3$

Migration is a **governance problem** as much as a cryptographic one. The curve is part of the consensus rules, so a change needs a soft fork, and holders then have to move their coins to the new type.

---

### The unknown threat

The other threat has no estimate and no plan: structure in the hard problem itself, discovered by a machine. What is published so far is covered in [[What AI has found in cryptography]], and points to erosion, not collapse. None of these results targets the curve Bitcoin uses.$^{5,6}$

The post-quantum destination faces the same scrutiny. The review group advises hybrid schemes and systems that can swap algorithms quickly, so that no single design carries all the trust.$^5$ That habit is called **crypto-agility**.


![Table comparing three threats to Bitcoin signatures: library bugs, a math flaw found by AI, and Shor's algorithm, by status, effect on Bitcoin and fix.](img/threat-map.webp)

The table puts them together and adds a third, library bugs, from [[What AI has found in cryptography|this note]].

---

### What would change the picture

- **A shortcut on the curve** — an attack on the elliptic curve problem that beats the square-root cost described in [[Why bitcoin does not use rsa|the previous note]].
- **A better lattice attack** — improvements that lower the cost for the real standards, which the review group calls the key open question.$^5$
- **A shared timetable** — NIST sets dates for retiring RSA and elliptic curves, but they are guidance, and no single body can make every system follow them.$^2$ The December 2nd company statement$^7$ asks for speed and sets no deadline. Which algorithms should move first, and who decides when?

---

### The question

Whether Bitcoin has more to worry about than Shor's algorithm depends on something nobody can answer yet. "*Can AI find structure in a problem where humans haven't?*"

> [!related] Related notes
> - [[What AI has found in cryptography]]
> - [[Why bitcoin does not use rsa]]

> [!sources] Sources
> 1. Google Quantum AI, resource estimates for elliptic curve cryptocurrencies: https://arxiv.org/abs/2603.28846
> 2. NIST IR 8547, transition to post-quantum cryptography: https://nvlpubs.nist.gov/nistpubs/ir/2026/NIST.IR.8547.pdf
> 3. BIP-360, Pay-to-Merkle-Root: https://github.com/bitcoin/bips/blob/master/bip-0360.mediawiki
> 4. Galaxy Research, Bitcoin and quantum computing risk: https://www.galaxy.com/insights/research/bitcoin-quantum-computing-risk
> 5. Cryptography Incident Review Group assessment: https://cirg.org/statements/1/
> 6. Anthropic, discovering cryptographic weaknesses: https://www.anthropic.com/research/discovering-cryptographic-weaknesses
> 7. Joint statement on transition to post-quantum cryptography, 2 December 2026: https://openai.com/index/joint-statement-post-quantum-cryptography/
> 8. ONCD, NSA and CISA joint statement: https://www.nsa.gov/Press-Room/Press-Releases-Statements/Press-Release-View/Article/4662453/joint-statement-from-oncd-nsa-and-cisa-on-recent-advances-in-cryptographic-and/
