From: Weidong Wang <weidongw@illinois.edu>
Date: Tue, 22 Dec 2026 21:40:58 -0600
Subject: [PATCH] ALSA: asihpi: Clear stream buffer before HPI_ISTREAM_READ
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-kbug-l2913-v1-1-f9daa62bfbe2@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAMlCK2sC/yXMTQ5AMBBA4avIrDXRIf6uIhZag0GQVkUi7q5Yf
 ov3LrBkmCyUwQWGDra8Lh4yDEAPzdKT4NYbMMJUIqKYlOvFjIWMBTUyi3Si2jzW4IPNUMfnN6v
 q39apkfT+HuC+H1js6YtuAAAA
X-Change-ID: 20261222-kbug-l2913-ea170c4bd83c
To: Jaroslav Kysela <perex@perex.cz>, Takashi Iwai <tiwai@suse.com>
Cc: linux-sound@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797997257; l=1402;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=w/QFXTWTtL38xAJROsieQRdGFIIravl1Go/XO4V5rWQ=;
 b=pLqiEuOewNlk2+uvXEYGDLJHqX4OAry9F4X6uoJqFjFAiuYbmykHwjbF+jrvBgMDqAS14mVbs
 pCsraOMda65AWSc80RZwDtigARfWYaqmqVt+QK21qI+IzB28S2wgzoV
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

For HPI_ISTREAM_READ, asihpi_hpi_ioctl() copies the requested size from
the vmalloc'ed stream buffer to user space even when the read fails and
nothing was written to it, leaking uninitialized or stale data. Clear
the buffer first.

Found by a static analysis tool.

Fixes: 719f82d3987a ("ALSA: Add support of AudioScience ASI boards")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  sound/pci/asihpi/hpioctl.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 sound/pci/asihpi/hpioctl.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/sound/pci/asihpi/hpioctl.c b/sound/pci/asihpi/hpioctl.c
index ec2da792e1c8..81cc71437015 100644
--- a/sound/pci/asihpi/hpioctl.c
+++ b/sound/pci/asihpi/hpioctl.c
@@ -262,6 +262,9 @@ long asihpi_hpi_ioctl(struct file *file, unsigned int cmd, unsigned long arg)
 					size);
 		}
 
+		if (size && wrflag == 1)
+			memset(pa->p_buffer, 0, size);
+
 		hpi_send_recv_f(&hm->m0, &hr->r0, file);
 
 		if (size && (wrflag == 1)) {

---
base-commit: 48f4c2276a92de7f89ecd1dd1c6609bd20658ed3
change-id: 20261222-kbug-l2913-ea170c4bd83c

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

