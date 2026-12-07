From: Leontii Maksimov <leontii.maksimov@tuta.com>
Date: Mon, 07 Dec 2026 03:21:34 +0100
Subject: [PATCH] media: em28xx: fix list corruption on disconnect of
 dual-TS devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-em28xx-fix-v1-1-aa6c332ed31d@tuta.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMywqAIBCF4VeJWSfo0EV6lWiRNtUEXdAKIXr3r
 JbfgfNf4MkxeaiSCxyd7HldIlSagB3bZSDBXTSgxEKhLAXNqEMQPQeBskWjbWbyzkI8bI7i/MX
 q5rc/zER2fwtw3w9jA7eabgAAAA==
X-Change-ID: 20261207-em28xx-fix-20a2b8c4b5dc
To: Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, stable@vger.kernel.org, 
 Leontii Maksimov <leontii.maksimov@tuta.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796610095; l=2951;
 i=leontii.maksimov@tuta.com; s=20261207; h=from:subject:message-id;
 bh=/lqv4I9e5iUaLu/fDMkUNy44Rbj8G51klIO+w4+qpPM=;
 b=Pcrhj4DwIV0VUFwZnu4ogF0x+2X6nNojTMCP8YlnT09De5yWgCPcXRu7BusFFPTWhnysMjdab
 BkdByvqiep+BEZFyI1Wrv7w34QhAFV6hpv8/qXcXDYWIUVUKEpFHp1N
X-Developer-Key: i=leontii.maksimov@tuta.com; a=ed25519;
 pk=B9JhJDRI0oSH4r3Epo13ucPf/+sUBcW6F+RAR5X+njs=
X-Endpoint-Received: by B4 Relay for leontii.maksimov@tuta.com/20261207 with auth_id=1773
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

em28xx_close_extension() unconditionally removes dev->dev_next->devlist
from em28xx_devlist, but the secondary device of a dual-TS board is not
on that list. em28xx_init_extension() links only the primary device,
and since commit 95f76f51937f ("media: em28xx: defer audio-only
extension registration") no other path links the secondary either.

The secondary is created by em28xx_duplicate_dev() with kmemdup() of
the primary, at a time when the primary is not linked yet, so its
devlist node is all zeroes. Disconnecting any dual-TS device therefore
calls list_del() on a node whose next and prev pointers are NULL.

With CONFIG_DEBUG_LIST=y this is caught and the kernel hits a BUG:

  em28xx 1-1:0.13: Identified as Hauppauge WinTV-dualHD DVB (card=99)
  ...
  em28xx 1-1:0.13: Disconnecting em28xx #1
  em28xx 1-1:0.13: Disconnecting em28xx
  list_del corruption, ff1100003fbf8250->next is NULL
  kernel BUG at lib/list_debug.c:52!
  RIP: 0010:__list_del_entry_valid_or_report+0xf2/0x200
  Call Trace:
   em28xx_close_extension+0x147/0x460
   em28xx_usb_disconnect+0x1a0/0x5b0

Without CONFIG_DEBUG_LIST the same disconnect ends in a general
protection fault in em28xx_close_extension().

Initialize the secondary's devlist node in em28xx_duplicate_dev(), so
that it is a valid empty list entry instead of a copy of the primary's
node. Removing it in em28xx_close_extension() is then harmless when the
secondary was never linked, and still unlinks it in trees where the
audio-only path links the secondary, which is the case the offending
commit addressed.

Found with syzkaller USB fuzzing, using an AI-assisted loop to triage
the fuzzer reports. The crash was then reproduced and analysed by hand.

Fixes: 826915b6b65e ("media: em28xx: fix use-after-free of dev_next->devlist on disconnect")
Cc: stable@vger.kernel.org
Signed-off-by: Leontii Maksimov <leontii.maksimov@tuta.com>
---
 drivers/media/usb/em28xx/em28xx-cards.c | 7 +++++++
 1 file changed, 7 insertions(+)

diff --git a/drivers/media/usb/em28xx/em28xx-cards.c b/drivers/media/usb/em28xx/em28xx-cards.c
index 1d4f30cba8..c40cf3efe8 100644
--- a/drivers/media/usb/em28xx/em28xx-cards.c
+++ b/drivers/media/usb/em28xx/em28xx-cards.c
@@ -4024,6 +4024,13 @@ static int em28xx_duplicate_dev(struct em28xx *dev)
 	sec_dev->devno = nr;
 	snprintf(sec_dev->name, 28, "em28xx #%d", nr);
 	sec_dev->dev_next = NULL;
+	/*
+	 * kmemdup() copied the primary's list node, which is not linked yet.
+	 * The secondary is reached through dev->dev_next and is not added to
+	 * em28xx_devlist, so give it a valid empty node that
+	 * em28xx_close_extension() can safely unlink.
+	 */
+	INIT_LIST_HEAD(&sec_dev->devlist);
 	dev->dev_next = sec_dev;
 	return 0;
 }

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261207-em28xx-fix-20a2b8c4b5dc

Best regards,
--  
Leontii Maksimov <leontii.maksimov@tuta.com>

