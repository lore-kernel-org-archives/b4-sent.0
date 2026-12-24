From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 23:46:38 -0600
Subject: [PATCH v3] efi: pstore: Skip variable names that do not fit the
 read buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l2405-v3-1-5c3d9dfe56dc@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAL2xLGsC/22NywrCMBBFf6VkbSSTPgiu/A9xkcekjpZWkrYop
 f9uUjcqLg/cc+7CIgbCyA7FwgLOFGnoE5S7gtmL7lvk5BIzKWQDEkp+M1PLO1mJmntVo1C2scZ
 YloR7QE+PLXY6vzlO5op2zIW8uFAch/Dc3mbIu7/hGThwbyWA905ri0fqOuoHint0E8vtWX7YE
 r5smWyrXVUp5WvtxY+9rusLR4Mo5PcAAAA=
X-Change-ID: 20261213-kbug-l2405-f85e08c6cbbc
To: Ard Biesheuvel <ardb@kernel.org>
Cc: Kees Cook <kees@kernel.org>, Tony Luck <tony.luck@intel.com>, 
 "Guilherme G. Piccoli" <gpiccoli@igalia.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, linux-efi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798091200; l=2590;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=33SF0/veD90uDe4YETP299mHx8kb4x8jcs6CllDeQpI=;
 b=Gi3E/SQJoeOrkVrCQ5d+YL7wt8Ek1ijy9pl1BnmSNFEoIm16PC64orBExCx9fMcUmmWdk2jT2
 ggJyStq+lOfBXrHmqBoprworSR7Yq4pXqM/mpAQMTcgeY6bgNUPaRlx
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

efi_pstore_read_func() parses the name from a 66 byte stack buffer. For
a name that fills the buffer, ucs2_as_utf8() writes no NUL, so sscanf()
can read past the buffer. Return -ENAMETOOLONG for such names and skip
them in efi_pstore_read(), so the enumeration continues.

Found by a static analysis tool.

Fixes: 5ee9c198a420 ("efi: Add support for using efivars as a pstore backend")
Fixes: 859748255b43 ("efi: pstore: Omit efivars caching EFI varstore access layer")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Changes in v3:
- Return -ENAMETOOLONG and skip the name in efi_pstore_read(), so the
  enumeration continues (Sashiko, Priyank Rathod).
- v1: https://lore.kernel.org/all/20261213-kbug-l2405-v1-1-fc211ffdaace@illinois.edu/
- v2: https://lore.kernel.org/all/20261221-kbug-l2405-v2-1-cad4488f5af0@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/firmware/efi/efi-pstore.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/firmware/efi/efi-pstore.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)

diff --git a/drivers/firmware/efi/efi-pstore.c b/drivers/firmware/efi/efi-pstore.c
index a5db3534f0a6..69c3a7341991 100644
--- a/drivers/firmware/efi/efi-pstore.c
+++ b/drivers/firmware/efi/efi-pstore.c
@@ -90,6 +90,11 @@ static int efi_pstore_read_func(struct pstore_record *record,
 	unsigned int part;
 	u64 time;
 
+	/* Skip names that do not fit in name[] with their NUL */
+	if (ucs2_strnlen(varname, DUMP_NAME_LEN) == DUMP_NAME_LEN ||
+	    ucs2_utf8size(varname) >= DUMP_NAME_LEN)
+		return -ENAMETOOLONG;
+
 	ucs2_as_utf8(name, varname, DUMP_NAME_LEN);
 
 	if (sscanf(name, "dump-type%u-%u-%d-%llu-%c",
@@ -162,6 +167,7 @@ static ssize_t efi_pstore_read(struct pstore_record *record)
 	efi_guid_t guid = LINUX_EFI_CRASH_GUID;
 	unsigned long varname_size;
 	efi_status_t status;
+	int ret;
 
 	for (;;) {
 		/*
@@ -197,7 +203,9 @@ static ssize_t efi_pstore_read(struct pstore_record *record)
 		if (efi_guidcmp(guid, LINUX_EFI_CRASH_GUID))
 			continue;
 
-		return efi_pstore_read_func(record, varname);
+		ret = efi_pstore_read_func(record, varname);
+		if (ret != -ENAMETOOLONG)
+			return ret;
 	}
 }
 

---
base-commit: 7c756181175d50200be487affa905e973f6cbaf5
change-id: 20261213-kbug-l2405-f85e08c6cbbc

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

