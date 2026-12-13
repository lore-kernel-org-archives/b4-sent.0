From: Weidong Wang <weidongw@illinois.edu>
Date: Sun, 13 Dec 2026 17:49:50 -0600
Subject: [PATCH] efi: pstore: Skip variable names that do not fit the read
 buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-kbug-l2405-v1-1-fc211ffdaace@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAB0vH2sC/yXMTQ5AMBBA4avIrDVp6yfiKmKhYzAI0qpIxN0Vy
 2/x3gWOLJODMrrA0sGO1yVAxRHg0Cw9CW6DQUudK60SMRnfi1mnMhNdkZEsMEdjEEKwWer4/GZ
 V/dt5MxLu7wHu+wF9bYFcbgAAAA==
X-Change-ID: 20261213-kbug-l2405-f85e08c6cbbc
To: Ard Biesheuvel <ardb@kernel.org>
Cc: Kees Cook <kees@kernel.org>, Tony Luck <tony.luck@intel.com>, 
 "Guilherme G. Piccoli" <gpiccoli@igalia.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, linux-efi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797205789; l=2062;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=11gs5L2sfmlop7/0zL7yvKngb9Kc4cbU8NsGipxCUKY=;
 b=qNvnOz5L61Djl1vT1IpuvSGEaBGWoNigheFW5is3wg9KGJPu2Vvvhb740FvU9wJ3O9wroJkgP
 076qyavVpiGDxtG7kz8H3h3ciRjwwQe25Xvbr2tLAf5ZvqsqOag2QHm
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

efi_pstore_read_func() converts an EFI variable name into a 66 byte
stack buffer with ucs2_as_utf8(). For names that fill the buffer the
result has no NUL terminator, so the sscanf() calls read past the
buffer for names with a long numeric tail, and record->priv is left
unterminated. Skip names that do not fit with their NUL. pstore never
writes such names, so only variables created outside pstore are
affected.

Found by a static analysis tool.

Fixes: 5ee9c198a420 ("efi: Add support for using efivars as a pstore backend")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/firmware/efi/efi-pstore.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/firmware/efi/efi-pstore.c | 11 +++++++++++
 1 file changed, 11 insertions(+)

diff --git a/drivers/firmware/efi/efi-pstore.c b/drivers/firmware/efi/efi-pstore.c
index a5db3534f0a6..4928effc6b65 100644
--- a/drivers/firmware/efi/efi-pstore.c
+++ b/drivers/firmware/efi/efi-pstore.c
@@ -197,6 +197,17 @@ static ssize_t efi_pstore_read(struct pstore_record *record)
 		if (efi_guidcmp(guid, LINUX_EFI_CRASH_GUID))
 			continue;
 
+		/*
+		 * efi_pstore_read_func() parses the name as a C string from a
+		 * DUMP_NAME_LEN byte buffer. Skip names that do not fit there
+		 * with their terminating NUL; efi_pstore_write() never creates
+		 * such names. The ucs2_strnlen() check bounds the walk of
+		 * ucs2_utf8size() to the first DUMP_NAME_LEN characters.
+		 */
+		if (ucs2_strnlen(varname, DUMP_NAME_LEN) == DUMP_NAME_LEN ||
+		    ucs2_utf8size(varname) >= DUMP_NAME_LEN)
+			continue;
+
 		return efi_pstore_read_func(record, varname);
 	}
 }

---
base-commit: 7c756181175d50200be487affa905e973f6cbaf5
change-id: 20261213-kbug-l2405-f85e08c6cbbc

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

