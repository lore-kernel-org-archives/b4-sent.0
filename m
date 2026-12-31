From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 30 Dec 2026 21:19:27 -0600
Subject: [PATCH] ALSA: usx2y: Check p4out_sent from the shared memory for
 negative values
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261230-kbug-v161-v1-1-ebaac5f27801@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAL7JNWsC/yXM0QpAMBSA4VfRubZyRsKryMVmxxwKbUhp7264/
 Orvv8GTY/LQJDc4OtnzukRgmkA/qsWSYBMNMpMlyjwTsz6sOLFEUaDRqlZkcqwg9pujga/v1Xa
 //aEn6vd3ACE8Mf/N9G0AAAA=
X-Change-ID: 20261230-kbug-v161-41dba9aed318
To: Takashi Iwai <tiwai@suse.com>, Jaroslav Kysela <perex@perex.cz>
Cc: linux-sound@vger.kernel.org, stable@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798687166; l=2093;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=zwmU8czOGR/K73JSW1Jrn1MAVxioZHQFXFKKkTvD8W0=;
 b=CHuYAjLNqmWlRxuhrH5wWNwMfGCc3hWvA01A+Micu1LgGIZUAk5EzBp0KZ45WSlYwcCflUezj
 l3ooaVaXvLDAXvEuEX5mGz1F+lfXFzQgM8r9TpQqelhA8KOqDZ7LuC7
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

i_usx2y_in04_int() reads the p4out ring index from p4out_sent, which
user space maps writable, but bounds it only from above. A negative
value indexes before the p4out array, leaking kernel memory to the
device or oopsing.

Read p4out_sent once and clamp a negative index to 0, as already done
for ctl_snapshot_last.

Found by a formal verification tool (CN) and AI-assisted code review.

Fixes: 1da177e4c3f41 ("Linux-2.6.12-rc2")
Cc: stable@vger.kernel.org
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code),
then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  sound/usb/usx2y/usbusx2y.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
- Tested under KASAN in QEMU with an emulated US-428. Without the patch,
  a negative p4out_sent written through the mmapped control page makes
  i_usx2y_in04_int() read before the p4out array: KASAN reports an
  out-of-bounds read, unrelated kernel memory is sent to the device, and
  a large negative value page-faults. With the patch the index is clamped
  to 0 and no report occurs.
---
 sound/usb/usx2y/usbusx2y.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/sound/usb/usx2y/usbusx2y.c b/sound/usb/usx2y/usbusx2y.c
index c33ee037557d..7f15c4954cbc 100644
--- a/sound/usb/usx2y/usbusx2y.c
+++ b/sound/usb/usx2y/usbusx2y.c
@@ -231,8 +231,8 @@ static void i_usx2y_in04_int(struct urb *urb)
 		       us428ctls->p4out_last != us428ctls->p4out_sent) {
 			for (j = 0; j < URBS_ASYNC_SEQ && !err; ++j) {
 				if (!usx2y->as04.urb[j]->status) {
-					send = us428ctls->p4out_sent + 1;
-					if (send >= N_US428_P4OUT_BUFS)
+					send = READ_ONCE(us428ctls->p4out_sent) + 1;
+					if (send >= N_US428_P4OUT_BUFS || send < 0)
 						send = 0;
 
 					p4out = us428ctls->p4out + send;

---
base-commit: e98de5351ed1f153c653cd434b09554201607764
change-id: 20261230-kbug-v161-41dba9aed318

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

