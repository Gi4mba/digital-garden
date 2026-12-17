---
title: RSA(I) - 1. Is AI capable of breaking cryptography?
description: What AI has actually found in cryptography, what each result touches and what it leaves alone.
image: img/rsa-1-ai-findings.webp
date: 2026-12-03
tags: cryptography
---
### TL;DR

Vulnerabilities come from [[What AI has found in cryptography#Bugs in the code|bugs in the implementation layer]] which is fixable, or [[What AI has found in cryptography#Weaknesses in the math|weaknesses in the underlying math]]. Anthropic published [[What AI has found in cryptography#A quantum attack on post-quantum standards|a quantum attack on the lattice family behind the new standards]] using frontier models, but it is far too costly to be practical today. An Anthropic mathematician also claimed a [[What AI has found in cryptography#Verified is not understood|proof of the Riemann hypothesis]]. Is our [[What AI has found in cryptography#What this adds up to|margin shrinking]]?

> [!status] Status as of 3 December 2026. This note relies on independent reviewers where they exist.

---

What AI has found in cryptography so far? I wanted to separate what AI has actually found in cryptography from what the headlines suggest. The findings are of three different kinds and none of them touches Bitcoin's signatures.

### Bugs in the code

In April, Anthropic reported that its model had found flaws in widely used cryptographic libraries. These came from programmers implementing algorithms incorrectly.$^1$ A flawed library gets patched, and the algorithm underneath is untouched.

This is the **implementation layer**. It is the one most likely to fail first, and the easiest to fix.

---

### Weaknesses in the math

In July, Anthropic described several attacks on the **algorithm layer**. Two stand out:

- **HAWK** — a post-quantum signature candidate, not yet deployed. The expected cost of recovering a key fell from 2^64 to 2^38 steps. The attack uses a symmetry in the underlying lattice that earlier work had suspected but nobody had verified. It stays exponential.$^1$
- **AES with 7 rounds** — the full cipher uses 10. The new attack is 200 to 800 times faster than the previous best, and still far from practical.$^1$

Studying a weakened version of a cipher is standard practice: it measures how much safety margin the full version has. Each result cost roughly 100,000 dollars in compute. Most of the human time went into checking the output.$^1$

---

### A quantum attack on post-quantum standards

On November 30th, Anthropic published four papers on lattice cryptography. The main one gives a quantum algorithm against certain lattice problems from the family that ML-KEM and ML-DSA, the new standards, are built on. An independent review group describes its cost as galactic: far more computation than the best known attacks, which are already out of reach. The group says improvements may come, and that whether they lower the cost for the real standards is the open question.$^{2,7}$

None of the papers concerns RSA or factoring.$^7$

Separately, on December 2nd, a joint US government statement said that AI companies had disclosed discoveries affecting some cryptography, and that this was not an immediate and widespread threat. It did not say which companies or discoveries it meant.$^4$

The same day, eight technology companies, Anthropic and OpenAI among them, published their own joint statement. It backs the government guidance and asks for a move to the NIST post-quantum standards as soon as possible. It sets no deadline and does not mention the AI results.$^3$

---

### Verified is not understood

An Anthropic mathematician claimed, with Claude, a proof of the Riemann hypothesis. A proof assistant called Lean certified it, and independent mathematicians say it is almost certainly true.$^5$ The Lean library behind it runs to about 17 million lines, no human has read it all, and the Clay Institute still lists the problem as active.$^{5,6}$

A machine can certify that something is correct before anyone understands why. That changes what "many experts reviewed it" can mean for an algorithm's safety.

---

### What this adds up to

Some results narrow a margin; none removes it. The HAWK symmetry had already been suspected, so one reading is that AI searches known ideas faster.$^1$ The lattice work and the Riemann case leave room for a harder question: does it also find ideas people would not have tried?

> [!related] Related notes
> - [[Why bitcoin does not use rsa]]
> - [[Known and unknown threats to Bitcoin]]

> [!sources] Sources
> 1. Anthropic, discovering cryptographic weaknesses: [https://www.anthropic.com/research/discovering-cryptographic-weaknesses](https://www.anthropic.com/research/discovering-cryptographic-weaknesses)
> 2. Cryptography Incident Review Group, initial assessment of the lattice papers: [https://cirg.org/statements/1/](https://cirg.org/statements/1/)
> 3. Joint statement on transition to post-quantum cryptography, 2 December 2026: [https://openai.com/index/joint-statement-post-quantum-cryptography/](https://openai.com/index/joint-statement-post-quantum-cryptography/)
> 4. ONCD, NSA and CISA joint statement, 2 December 2026: [https://www.nsa.gov/Press-Room/Press-Releases-Statements/Press-Release-View/Article/4662453/joint-statement-from-oncd-nsa-and-cisa-on-recent-advances-in-cryptographic-and/](https://www.nsa.gov/Press-Room/Press-Releases-Statements/Press-Release-View/Article/4662453/joint-statement-from-oncd-nsa-and-cisa-on-recent-advances-in-cryptographic-and/)
> 5. Scientific American on the Riemann proof: [https://www.scientificamerican.com/article/the-ai-riemann-hypothesis-proof-is-almost-certainly-true-independent-mathematicians-attest/](https://www.scientificamerican.com/article/the-ai-riemann-hypothesis-proof-is-almost-certainly-true-independent-mathematicians-attest/)
> 6. Clay Mathematics Institute, Riemann hypothesis: [https://www.claymath.org/millennium/riemann-hypothesis/](https://www.claymath.org/millennium/riemann-hypothesis/)
> 7. Tenable, Anthropic's lattice cryptography papers and what they mean for post-quantum security: [https://www.tenable.com/blog/anthropics-lattice-cryptography-papers-what-they-mean-for-post-quantum-security](https://www.tenable.com/blog/anthropics-lattice-cryptography-papers-what-they-mean-for-post-quantum-security)
