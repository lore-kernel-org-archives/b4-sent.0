From: John Vrachnis <john.al.vra@gmail.com>
Subject: [PATCH RFC 0/2] crypto: asymmetric_keys/x509 - Accept certs that
 use the obsolete AKID (2.5.29.1)
Date: Wed, 09 Dec 2026 21:48:02 +0200
Message-Id: <20261209-x509-obsolete-akid-v1-0-508e015502b6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQrCMBAF0KsMf92BmWhFsxU8gFtxUZNRB6Upi
 Uih9O6C7wBvQbPq1hBpQbWvNy8jImlHSM9hfBh7RiQECTvVsOW5lwOXWytv+xgPL8+cRLJK0n4
 fNugIU7W7z//0gvPpiOu6/gAxq35eaQAAAA==
X-Change-ID: 20261124-x509-obsolete-akid-c00d10c15823
To: David Howells <dhowells@redhat.com>, Lukas Wunner <lukas@wunner.de>, 
 Ignat Korchagin <ignat@linux.win>, Herbert Xu <herbert@gondor.apana.org.au>, 
 "David S. Miller" <davem@davemloft.net>
Cc: keyrings@vger.kernel.org, linux-crypto@vger.kernel.org, 
 linux-kernel@vger.kernel.org, John Vrachnis <john.al.vra@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796845683; l=11380;
 i=john.al.vra@gmail.com; s=20261124; h=from:subject:message-id;
 bh=ro7SaMGCcAp92jX5Uje4iGGM49zbw8jiaOgYf8JvC5Y=;
 b=nw4KHCDHfwaDZYNiFTzPqh6RR6D+ZottQvoJwXAMs6WfYLL0gilDCZ0Hx+MjqeDQvotLmvH1d
 XGObmuoCpwEA7vL8pMuW7AAq2eI+mPs8giIaR8mxdkYohLLA7S7vqbF
X-Developer-Key: i=john.al.vra@gmail.com; a=ed25519;
 pk=dsOoK9BfFDyY0QBd5ot7lbyvsclTm7pCUIO6KCzcalc=
X-Endpoint-Received: by B4 Relay for john.al.vra@gmail.com/20261124 with auth_id=1629
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On a Gigabyte X670 AORUS ELITE AX (BIOS F42f), every boot logs, twice:

  integrity: Loading X.509 certificate: UEFI:db
  integrity: Problem loading X.509 certificate -22
  integrity: Error adding keys to platform keyring UEFI:db

Users of other Gigabyte boards on other distributions report the same
pair of errors.  The db holds seven certificates.  The five Microsoft
ones load; the two "CN=GIGABYTE" ones don't:

                 cert6                       cert7
  Subject        CN=GIGABYTE                 CN=GIGABYTE
  Issuer         CN=GIGABYTE                 CN=GIGABYTE
  Serial         34cc1b4e...                 negative (-77759bf8...)
  Validity       2022-09-30 .. 2027-09-30    2023-09-05 .. 2053-09-05
  Key / sig      RSA-2048 / 4096-bit sig     RSA-4096 / 2048-bit sig
  Extensions     basicConstraints CA:TRUE,   2.5.29.1 only
                 2.5.29.1
  SKID           none                        none
  2.5.29.35      none                        none
  2.5.29.1 [0]   6b4a8aec403b7d31...         654b668a864d76e8...
  2.5.29.1 [1]   Name CN=GIGABYTE            Name CN=GIGABYTE
  2.5.29.1 [2]   62841e21...                 7fd057df...

Both are self-issued but not self-signed: a different GIGABYTE key
signed them, and only the obsolete X.509 v2 draft authorityKeyIdentifier
extension (2.5.29.1) says which.  The parser doesn't know that OID, so
x509_check_for_self_signed() treats them as self-signed, verifies the
signature with the certificate's own key and fails.  The error is
-EINVAL; in my tests a same-size wrong key gave -EINVAL too, so the
mismatched key and signature sizes are not what causes it.  Linux needs
neither certificate to boot.  The cost is the error messages, and the
vendor's db keys are missing from the platform keyring.

Patch 1 recognises 2.5.29.1 and, only when there is no 2.5.29.35, uses
its [0] keyIdentifier as auth_ids[1].  Patch 2 adds KUnit cases.

Design notes:

 - x509_akid_decoder can't be reused: in 2.5.29.1, [1] holds a Name,
   not GeneralNames.  I tried it: cert6 and cert7 then fail with
   -EBADMSG instead of -EINVAL.  Patch 1 takes only [0] and parses it by
   hand, as x509_process_extension() already does for SKID, keyUsage
   and basicConstraints.

 - 2.5.29.1 is only looked at after the main decode, if no 2.5.29.35
   was seen.  So 2.5.29.35 wins whichever order the extensions come in.

 - A malformed 2.5.29.1, or one without [0], is ignored as it is today,
   so no certificate that loads now is rejected.

Does this make anything less strict?  For parsing, yes, in a narrow
case: a self-issued certificate whose 2.5.29.1 names another key now
parses without a signature check.  That is what a 2.5.29.35 AKID
already gets today, and what any certificate with Issuer != Subject
gets.  The self-signature check at parse time does not decide trust.
Where trust is decided, nothing changes:

 - restrict_link_by_signature() (builtin, secondary, and
   key_or_keyring restrictions) finds the signer in the trust keyring
   by auth_ids and calls verify_signature().  An auth_ids[1] from
   2.5.29.1 only lets the right signer be found; the signature must
   still verify.

 - pkcs7_validate_trust_one() also ends in verify_signature() against a
   trusted key.

 - A certificate whose 2.5.29.1 keyIdentifier equals its own SKID is
   still checked as self-signed, and still rejected if that signature
   is bad.

 - restrict_link_by_ca() checks no signatures and already accepts any
   CA certificate with Issuer != Subject.  The platform keyring has no
   restriction.

Testing, in virtme-ng (x86_64, cryptodev-2.6 master at 04cd6899a7
plus these patches, KEYS, ASYMMETRIC_KEY_TYPE, X509_CERTIFICATE_PARSER,
SYSTEM_TRUSTED_KEYRING, RSA, SHA256, KUnit).  Python
(python3-cryptography) generated 36 certificates, loaded with
"keyctl padd asymmetric" into an unrestricted session keyring, a keyring
restricted with key_or_keyring:<ring holding a test CA>, and one
restricted with builtin_trusted.  The real db certificates were loaded
too.

  case                                             before    after
  ---------------------------------------------------------------------
  self-issued, other key, no AKID (2 variants)     EINVAL    EINVAL
  + 2.5.29.1 naming signer (3 variants)            EINVAL    loads
  + 2.5.29.35 naming signer                        loads     loads
  self-signed                                      loads     loads
  self-signed + 2.5.29.1 naming itself             loads     loads
  2.5.29.1 claims "self", bad signature            EINVAL    EINVAL
  both AKIDs, 2.5.29.35 -> signer (both orders)    loads     loads
  both AKIDs, 2.5.29.35 -> self, bad sig (both)    EINVAL    EINVAL
  self-signed + malformed 2.5.29.1 (5 variants)    loads     loads
  self-issued, other key, empty 2.5.29.1           EINVAL    EINVAL
  Issuer != Subject, forged sig, no AKID           loads     loads
  restricted: 2.5.29.1 cert signed by trusted CA   EINVAL    loads
  restricted: 2.5.29.1 names CA, forged sig        EINVAL    EINVAL
  restricted: 2.5.29.1 names unknown key           rejected  ENOKEY
  restricted: 2.5.29.35 signed by CA / forged      loads/EINVAL (same)
  restricted: self-signed, w/ and w/o 2.5.29.1     rejected  rejected
  builtin_trusted: CA-signed / forged / self       rejected  ENOKEY
  real cert5 (Microsoft PCA 2011)                  loads     loads
  real cert6 (GIGABYTE)                            EINVAL    loads
  real cert7 (GIGABYTE)                            EINVAL    loads

The errno for a bad RSA signature varies with the random test keys
(EINVAL or EBADMSG).  Only load/reject is asserted.  KUnit x509_parser:
9/9 pass with both patches.  With only patch 2, x509_old_akid and
x509_old_akid_kid_only fail as expected.

checkpatch --strict: clean apart from one CamelCase CHECK, which
follows the existing OID_* naming.  W=1 C=1 (sparse) and smatch on
crypto/asymmetric_keys/: no warnings.

Boot path: QEMU with OVMF (Secure Boot build) in Setup Mode, with the
db variable set to a byte-for-byte dump of the board's db.  Without the
patch, load_uefi_certs() logs the same "Problem loading X.509
certificate -22" / "Error adding keys to platform keyring UEFI:db" pair
twice.  With it, all seven certificates end up in .platform.

Fuzzing: 1500 certificates with a random 2.5.29.1 value (well formed,
non-minimal and long-form lengths, truncated, wrong tags, oversized or
empty keyIdentifier, trailing bytes, junk), in four shapes: self-signed;
self-issued by another key with and without SKID; and with a 2.5.29.35
as well.  A Python copy of the parsing rules predicts each result.  All
1500 matched before and after the patch (217 change, as predicted),
with KASAN, UBSAN, lockdep, PROVE_RCU, DEBUG_PAGEALLOC, SLUB_DEBUG_ON
and DEBUG_OBJECTS enabled; no reports, and kmemleak found no leaks.

Trusted keyrings, module signing and PKCS#7: a kernel with a test CA
("Test Vendor") built in via CONFIG_SYSTEM_TRUSTED_KEYS, booted with
module.sig_enforce=1.  The intermediates are self-issued "Test Vendor"
certificates with their own key, like the GIGABYTE ones.  For each, a
PKCS#7 message signed by a leaf certificate, with the intermediate
embedded in the message, was checked with the pkcs7_test key type
against the builtin keyring; then the intermediate was added to
.secondary_trusted_keys; then a module signed with its key was loaded:

  intermediate                  PKCS#7 chain   secondary add   module
                                before/after   before/after    before/after
  2.5.29.1 -> CA, signed by CA  rej / ok       rej / ok        rej / ok
  2.5.29.1 -> CA, forged        rej / rej      rej / rej       rej / rej
  no AKID, signed by CA         rej / rej      rej / rej       rej / rej
  2.5.29.35 -> CA (control)     ok  / ok       ok  / ok        ok  / ok

An unsigned module was refused in every run.  The patched kernel
rejects the forged intermediate when it checks the signature, not
while parsing.

The parser was also built as a module (x509_key_parser, public_key and
oid_registry all =m): the KUnit suite, the 39 cases and the fuzz set
pass, across two load/unload cycles.

KUnit x509_parser also passes 9/9 under QEMU on i386, 32-bit ARM
(clang) and big-endian s390 (clang).  W=1 builds are clean with clang
for x86_64, arm64, s390 and big-endian ppc64, with gcc for i386, with
the KUnit test as a module, and for allnoconfig.

Not tested: real hardware (no test kernel was installed on the affected
machine).  On big-endian, only the KUnit cases were run.

Other X.509 code doesn't take 2.5.29.1 either: OpenSSL 3 treats the
2.5.29.1 intermediate above as a self-signed root ("self-signed
certificate in certificate chain"), and chains the 2.5.29.35 one.

Prior art: Lee, Chun-Yi's "X.509: Add messages for obsolete OIDs" in
2019 [1][2], for Acer db certificates that failed with -EBADMSG and used
both 2.5.29.1 and the obsolete sha1WithRSASignature OID.  It went the
other way: it logged a message and returned -ENOPKG for 2.5.29.1 (which
it called subjectKeyIdentifier), so such certificates would always be
rejected.  Mimi Zohar gave a Reviewed-by; there was no further reply
after a ping in July 2019, and it was not merged.  I found no code
handling 2.5.29.1 in the current tree.

[1] https://lore.kernel.org/all/20190322062738.19852-1-jlee@suse.com/
[2] https://lore.kernel.org/all/20190502041202.30753-1-jlee@suse.com/

There is no Fixes: tag.  2.5.29.1 has never been supported, so no
single commit introduced this.

Questions for the maintainers:

 1. Do you want this at all?  Or should certificates that only use the
    obsolete OID stay rejected, with the fix left to firmware vendors?
    The X.509 v2 draft extension was superseded long ago, but such
    certificates seem to be shipping in current firmware.

 2. If you want it: is taking only [0] enough?  [1] + [2] could also
    fill auth_ids[0], at the cost of more parsing code.

 3. Should it go to stable, given that the effect is only log noise and
    missing platform keys?

AI disclosure: this series was written with the help of an AI coding
assistant (Claude Code, model Claude Opus 5.5).  I gave it my root-cause
analysis and the facts about the certificates, and asked it to write a
generator for test certificates and a keyctl runner, find the tree and
maintainers, implement the smallest fix, test it under virtme-ng before
and after, run checkpatch/sparse/smatch, and draft this letter.  It
wrote the code, tests and text.  I reviewed all of it and can answer
for it.  The test scripts are available on request.

---
John Vrachnis (2):
      crypto: asymmetric_keys/x509 - Use the obsolete authorityKeyIdentifier
      crypto: asymmetric_keys/x509 - Test the obsolete authorityKeyIdentifier

 crypto/asymmetric_keys/x509_cert_parser.c |  67 ++++++++++++++
 crypto/asymmetric_keys/x509_parser_test.c | 149 +++++++++++++++++++++++++++++-
 include/linux/oid_registry.h              |   1 +
 3 files changed, 212 insertions(+), 5 deletions(-)
---
base-commit: 04cd6899aaaeeab82afb97e58eb8619fde35b47d
change-id: 20261124-x509-obsolete-akid-c00d10c15823

Best regards,
-- 
John Vrachnis <john.al.vra@gmail.com>

