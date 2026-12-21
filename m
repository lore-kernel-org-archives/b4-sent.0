From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 21 Dec 2026 16:42:27 -0600
Subject: [PATCH v2] efi: pstore: Skip variable names that do not fit the
 read buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-kbug-l2405-v2-1-cad4488f5af0@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAFKrKWsC/22NQQ6CMBBFr0JmbQ1ThRBX3sOwoNMpjBIgLSUaw
 t0tuHX5kvffXyGwFw5wy1bwvEiQcUigTxlQ1wwtK7GJQee6RI0X9TKxVb2+5oVyVcF5RSUZQ5A
 Gk2cn7yP2qH8conkyzXthNzoJ8+g/x9uCu/c3vKBC5UgjOmebhvgufS/DKOHMNkK9bdsXciW+A
 rkAAAA=
X-Change-ID: 20261213-kbug-l2405-f85e08c6cbbc
To: Ard Biesheuvel <ardb@kernel.org>
Cc: Kees Cook <kees@kernel.org>, Tony Luck <tony.luck@intel.com>, 
 "Guilherme G. Piccoli" <gpiccoli@igalia.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, linux-efi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892946; l=2236;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=nY7PEeFXUCQkhh/aSrKGX3lCvivcmwH3iFxN/fD8m2Q=;
 b=ueGdVP5wmYEsvjX7khkIr+qhiYbSvqkZF7ExRm8pEr2lELXI8B/Pr9TgQDxqXtGAG4+4pPaws
 YEEWHOH1D25BoWHOmlwQ+/zkTwYSQIIWy+SXwRVm69rn0dZlxD8Hj2I
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

efi_pstore_read_func() converts an EFI variable name into a 66 byte
stack buffer with ucs2_as_utf8(). For names that fill the buffer the
result has no NUL terminator, so the sscanf() calls read past the
buffer for names with a long numeric tail, and record->priv is left
unterminated. Ignore names that do not fit with their NUL, as names
that do not parse are ignored. pstore never writes such names, so only
variables created outside pstore are affected.

Found by a static analysis tool.

Fixes: 5ee9c198a420 ("efi: Add support for using efivars as a pstore backend")
Fixes: 859748255b43 ("efi: pstore: Omit efivars caching EFI varstore access layer")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Changes in v2:
- Move the check into efi_pstore_read_func() (Ard)
- Add Fixes: 859748255b43 (Priyank)
- v1: https://lore.kernel.org/all/20261213-kbug-l2405-v1-1-fc211ffdaace@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/firmware/efi/efi-pstore.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/firmware/efi/efi-pstore.c | 9 +++++++++
 1 file changed, 9 insertions(+)

diff --git a/drivers/firmware/efi/efi-pstore.c b/drivers/firmware/efi/efi-pstore.c
index a5db3534f0a6..140316f9e98d 100644
--- a/drivers/firmware/efi/efi-pstore.c
+++ b/drivers/firmware/efi/efi-pstore.c
@@ -90,6 +90,15 @@ static int efi_pstore_read_func(struct pstore_record *record,
 	unsigned int part;
 	u64 time;
 
+	/*
+	 * name[] is parsed as a C string, so ignore names that do not fit
+	 * with their NUL, like other names that do not parse.
+	 * efi_pstore_write() never creates such names.
+	 */
+	if (ucs2_strnlen(varname, DUMP_NAME_LEN) == DUMP_NAME_LEN ||
+	    ucs2_utf8size(varname) >= DUMP_NAME_LEN)
+		return 0;
+
 	ucs2_as_utf8(name, varname, DUMP_NAME_LEN);
 
 	if (sscanf(name, "dump-type%u-%u-%d-%llu-%c",

---
base-commit: 7c756181175d50200be487affa905e973f6cbaf5
change-id: 20261213-kbug-l2405-f85e08c6cbbc

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

