From: Weidong Wang <weidongw@illinois.edu>
Date: Sun, 06 Dec 2026 19:03:28 -0600
Subject: [PATCH] ASoC: SOF: debug: Fix out-of-bounds read in
 sof_dfsentry_read()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-kbug-sof-dfsentry-read-v1-1-fec0a49ff734@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAN8FFmsC/yXMTQqDMBBA4avIrDtgAkbpVUoX+ZnoKMQyo6VFv
 HvTdvkt3jtASZgUrs0BQk9WXkuFuTQQJ19GQk7VYFvrjLEDLmEfUdeMKSuVTd4o5BN2vfGxc60
 LsYcaP4Qyv37j2/1v3cNMcfve4Dw/UsDnynoAAAA=
X-Change-ID: 20261128-kbug-sof-dfsentry-read-571ac5606bc7
To: Mark Brown <broonie@kernel.org>, Liam Girdwood <lgirdwood@gmail.com>, 
 Peter Ujfalusi <peter.ujfalusi@linux.intel.com>, 
 Bard Liao <yung-chuan.liao@linux.intel.com>, 
 Daniel Baluta <daniel.baluta@nxp.com>
Cc: Kai Vehmanen <kai.vehmanen@linux.intel.com>, 
 Pierre-Louis Bossart <pierre-louis.bossart@linux.dev>, 
 Vijendar Mukunda <Vijendar.Mukunda@amd.com>, 
 Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>, 
 Ranjani Sridharan <ranjani.sridharan@linux.intel.com>, 
 sound-open-firmware@alsa-project.org, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796605407; l=2230;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=h6HIYHznWcGiuIlhIbwLNP7Zt1i5dhFAiDtgw8E8EPE=;
 b=IuRVBMDsIHmogOzx5b6ZA5+ACI7qnGAoiSOnEOICHhBY/9SqSA/SD4U6rB6Y2n2mJW3TKt9P6
 6oSz0DexdvhDB1rFPQa73BmZ0Gg9I0pyhUzsbTRBh+xcrc9fY83tGae
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

sof_dfsentry_read() aligns the start position down to four bytes and
reads through a buffer of ALIGN(count, 4) bytes. For an unaligned start
an extra u32 is added, but only if pos + size + 4 < dfse->size.
Otherwise copy_to_user() of count bytes from buf + skip can read up to
3 bytes past the kzalloc()ed buffer.

For example, reading 56 bytes at offset 1 of the 60 byte fw_version
entry gives pos = 0 and size = 56. The check 0 + 56 + 4 < 60 fails and
bytes 1..56 of a 56 byte buffer are copied.

Size the buffer as ALIGN(skip + count, 4), capped to the bytes left in
the entry.

Found by a static analysis tool.

Fixes: 86b02f71ccf3 ("ASoC: SOF: Add driver debug support.")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): sound/soc/sof/debug.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 sound/soc/sof/debug.c | 16 +++++++---------
 1 file changed, 7 insertions(+), 9 deletions(-)

diff --git a/sound/soc/sof/debug.c b/sound/soc/sof/debug.c
index c648b9b22d4d..ee4c77577378 100644
--- a/sound/soc/sof/debug.c
+++ b/sound/soc/sof/debug.c
@@ -44,15 +44,13 @@ static ssize_t sof_dfsentry_read(struct file *file, char __user *buffer,
 	/* align io read start to u32 multiple */
 	pos = ALIGN_DOWN(pos, 4);
 
-	/* intermediate buffer size must be u32 multiple */
-	size = ALIGN(count, 4);
-
-	/* if start position is unaligned, read extra u32 */
-	if (unlikely(pos != *ppos)) {
-		skip = *ppos - pos;
-		if (pos + size + 4 < dfse->size)
-			size += 4;
-	}
+	/* bytes to skip in the intermediate buffer if start is unaligned */
+	skip = *ppos - pos;
+
+	/* read u32 multiples, but never beyond the end of the entry */
+	size = ALIGN(skip + count, 4);
+	if (size > dfse->size - pos)
+		size = dfse->size - pos;
 
 	buf = kzalloc(size, GFP_KERNEL);
 	if (!buf)

---
base-commit: b0d43948d45bef795e4769b88179ba598382bc4f
change-id: 20261128-kbug-sof-dfsentry-read-571ac5606bc7

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

