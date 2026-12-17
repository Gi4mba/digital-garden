---
title: "RSA(I) - Update: The Mystery of Cryptographic December"
description: What moved on secp256k1's safety margin after 3 December, how Bitcoin developers are moving and what still needs monitoring.
date: 2026-12-17
image: img/rsa-4-ecdsa-update.webp
tags: cryptography
---
### TL;DR

Since 3 December, Anthropic and OpenAI have [[The Mystery of Cryptographic December#What the labs said|confirmed a weakness exists]], without naming a curve. Google, Microsoft and the UK's cyber agency moved before any proof went public. Bitcoin's developers went from a shared statement to a [[The Mystery of Cryptographic December#Bitcoin's response|concrete roadmap]], and one of them argues the curve's own efficiency trick could be working against it. An [[The Mystery of Cryptographic December#Do not confuse these two findings|uncorrelated older result]] keeps getting mixed up in coverage with this one.

> [!status] Status as of 17 December 2026: covers only what moved since 3 December. It's assuming you've read the related previous notes.

---


### What the labs said

On 5 December, Anthropic and OpenAI confirmed that they had "found weaknesses in some of the cryptography that protects the internet", discovered while testing unreleased models.$^1$ No curve is named. The government's own advisory, separately, told operators of national security systems to inventory every elliptic curve except P-384 and P-521.$^2$ A detail nobody has explained, since a classical attack would not obviously spare the larger curves too.

Before any of this was confirmed, three organizations moved as if it already were. Google set a date, 15 March 2027, after which Chrome stops trusting certificate authorities still using P-256 (about a quarter of Chrome's valid certificates).$^3$ Microsoft matched the deadline for Edge a day later.$^4$ The UK's National Cyber Security Centre confirmed through a separate channel that "a discovery(...) is new, and valid," while adding there is no immediate threat to the public.$^5$ Companies do not usually touch live infrastructure over an unproven rumor.

Anthropic's own researchers estimate the cost of a classical attack at "hundreds of millions to billions of dollars", without saying whether that is the price of one key or of all of them together.$^6$ One hypothesis in circulation, attributed to cryptographer Alfred Menezes and explicitly labeled speculation by its own author, is that the attack reduces 256-bit security from about 2^128 to something nearer 2^85: a cube-root instead of a square-root attack. It rests mainly on the government's choice to keep allowing P-384 and P-521.$^7$

### Bitcoin's response

On 3 December, nine developers, Pieter Wuille among them, named post-quantum signatures Bitcoin's top priority and set an end-of-January 2027 deadline for draft proposals.$^{11}$ On 7 December, Antoine Poinsot and the same group posted a concrete design: a new output type combining SHRINCS, a hash-based signature scheme, with an optional P-521 curve.$^{12}$ A draft BIP for SHRINCS, numbered 363, is open, not merged.$^{13}$ James O'Beirne objected that the design offers no way to keep using secp256k1 alone, which he thinks will make wallets reluctant to migrate at all.$^{14}$

On 12 December, Tim Ruffing published the post that reset the conversation.$^8$ He points to the 2015 Logjam attack on Diffie-Hellman as the shape a bad outcome could take: one expensive, one-time computation, after which every key sharing that group becomes cheap to break individually. If the new attack works the same way, all exposed coins *together* may be worth the one-time cost. He also raises a structural point nobody had made publicly before: secp256k1 is built around a fast shortcut (Koblitz curve) that P-256 and most other curves lack.$^9$ That shortcut already speeds up the best known attack by a small factor; whether it also helps a new, unpublished one is unknown. The same day, Sjors Provoost proposed a lighter alternative: output leaves that use secp256k1, P-521, or both, leaving quantum resistance to a later upgrade.$^{10}$

### An unrelated discovery

On 16 October, Anthropic published something unrelated: the seeds behind five NIST elliptic curves, unexplained for 25 years, turned out to come from an ordinary 1990s random-number generator seeded with a Unix timestamp.$^{15}$ Bitcoin does not use those curves anyway. The two stories keep appearing side by side in coverage; they are not the same claim, and neither depends on the other.

### Worth to watch

- Whether either lab ever says if the finding applies to secp256k1.
- Whether Poinsot's design, Provoost's lighter one, or something else gets traction, and what happens to BIP 363 in the meantime.
- Separately, academics using heavy AI assistance published in mid-December the first attack on this same problem that is provably faster than brute force,$^{16,17}$ with a version aimed specifically at secp256k1.$^{18}$ According to the authors themselves it is unrelated to the labs' finding and not a threat today. Worth tracking as it is the first time anyone has found and checked an attack like this in public.

[[Known and unknown threats to Bitcoin#The question|The question the earlier notes left open]] is still open. What changed is that the people deciding how fast Bitcoin moves no longer think they can afford to wait for the answer.

> [!related] Related notes
> - [[What AI has found in cryptography]]
> - [[Why bitcoin does not use rsa]]
> - [[Known and unknown threats to Bitcoin]]

> [!sources] Sources
> 1. Anthropic and OpenAI, joint statement on recent advances in cryptography, 5 December 2026: [https://www.anthropic.com/news/joint-statement-cryptography](https://www.anthropic.com/news/joint-statement-cryptography)
> 2. NSA, advisory on immediate actions to push toward PQC, 2 December 2026: [https://www.nsa.gov/Press-Room/Press-Releases-Statements/Press-Release-View/Article/4662430/nsa-advises-immediate-transition-to-post-quantum-cryptography-to-protect-nation/](https://www.nsa.gov/Press-Room/Press-Releases-Statements/Press-Release-View/Article/4662430/nsa-advises-immediate-transition-to-post-quantum-cryptography-to-protect-nation/)
> 3. Google, keeping HTTPS connections safe in Chrome: [https://blog.google/security/keeping-https-connections-safe-in-chrome](https://blog.google/security/keeping-https-connections-safe-in-chrome)
> 4. Microsoft, post-quantum certificate changes coming to Microsoft Edge, 4 December 2026: [https://blogs.windows.com/msedgedev/2026/12/04/post-quantum-certificate-changes-coming-to-microsoft-edge](https://blogs.windows.com/msedgedev/2026/12/04/post-quantum-certificate-changes-coming-to-microsoft-edge)
> 5. The Record, UK cyber agency confirms new encryption threat, separate from Anthropic research, 3 December 2026: [https://therecord.media/uk-cryptography-cyber-encryption](https://therecord.media/uk-cryptography-cyber-encryption)
> 6. Dustin Volz and Kate Conger, How an Encryption Breakthrough by A.I. Ignited a Race to Protect the Internet, The New York Times, 9 December 2026: [https://www.nytimes.com/2026/12/09/us/anthropic-ai-encryption-internet-security.html](https://www.nytimes.com/2026/12/09/us/anthropic-ai-encryption-internet-security.html)
> 7. Alfred Menezes on LinkedIn, and Neal Koblitz and Alfred Menezes, "A Riddle Wrapped in an Enigma," 2015: [https://www.linkedin.com/feed/update/urn:li:activity:7534562438206275584/](https://www.linkedin.com/feed/update/urn:li:activity:7534562438206275584/), [https://eprint.iacr.org/2015/1018](https://eprint.iacr.org/2015/1018)
> 8. Tim Ruffing, "Why Bitcoin needs to move off secp256k1 quickly," Delving Bitcoin, 12 December 2026: [https://delvingbitcoin.org/t/why-bitcoin-needs-to-move-off-secp256k1-quickly/3588](https://delvingbitcoin.org/t/why-bitcoin-needs-to-move-off-secp256k1-quickly/3588)
> 9. SEC 2: Recommended Elliptic Curve Domain Parameters, version 2.0: [https://www.secg.org/sec2-v2.pdf](https://www.secg.org/sec2-v2.pdf)
> 10. Sjors Provoost, reply in the same thread, 12 December 2026: [https://delvingbitcoin.org/t/why-bitcoin-needs-to-move-off-secp256k1-quickly/3588/20](https://delvingbitcoin.org/t/why-bitcoin-needs-to-move-off-secp256k1-quickly/3588/20)
> 11. Pieter Wuille et al., "Joint statement on post-quantum signature prioritization," Delving Bitcoin, 3 December 2026: [https://delvingbitcoin.org/t/joint-statement-on-post-quantum-signature-prioritization/3166](https://delvingbitcoin.org/t/joint-statement-on-post-quantum-signature-prioritization/3166)
> 12. Antoine Poinsot et al., "Design for a Bitcoin cryptography upgrade," Delving Bitcoin, 7 December 2026: [https://delvingbitcoin.org/t/design-for-a-bitcoin-cryptography-upgrade/3338](https://delvingbitcoin.org/t/design-for-a-bitcoin-cryptography-upgrade/3338)
> 13. BIP 363, SHRINCS: a hash-based semi-stateful signature scheme (open): [https://github.com/bitcoin/bips/pull/2407](https://github.com/bitcoin/bips/pull/2407)
> 14. James O'Beirne, reply in the same thread, 8 December 2026: [https://delvingbitcoin.org/t/design-for-a-bitcoin-cryptography-upgrade/3338/6](https://delvingbitcoin.org/t/design-for-a-bitcoin-cryptography-upgrade/3338/6)
> 15. Anthropic, Claude reveals ECDSA curve origins, 16 October 2026: [https://www.anthropic.com/research/ecdsa-curve-origins](https://www.anthropic.com/research/ecdsa-curve-origins)
> 16. Kaiyi Zhang, "Some Progress on the Discrete Logarithm Problem," December 2026: [https://www.kaiyizhang.com/articles/discrete-logarithms.html](https://www.kaiyizhang.com/articles/discrete-logarithms.html)
> 17. Akshima et al., improved by Eike Kiltz, "Elliptic Curve Discrete Logarithms in L[1/2,2] Time": [https://hexagonmath.org/2612.03048v1](https://hexagonmath.org/2612.03048v1)
> 18. Raullen Chai and Xinxin Fan, secp256k1-specific analysis: [https://github.com/raullenchai/open-research/tree/main/secp256k1-lhalf](https://github.com/raullenchai/open-research/tree/main/secp256k1-lhalf)