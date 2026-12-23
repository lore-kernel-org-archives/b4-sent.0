From: James Sawyer <james@jamessawyer.co.uk>
Date: Wed, 23 Dec 2026 12:24:59 +0000
Subject: [PATCH] misc: genwqe: require CAP_SYS_ADMIN to update the card
 flash
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-genwqe-flash-cap-v1-1-c29749a7d979@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CQAxA0auQrm0iBQnxKsbFMLRQYwacKpAQ7
 s6Ay7f4fwXjqGxwz1aIPKnpEBLySwa+d6Fj1DYZ6EpVTlRgx2H+MMrbWY/ejViSVHKra6HCQcr
 GyKLLuXw8/7Zf82L/PT6wbTtFysAidAAAAA==
X-Change-ID: 20261223-genwqe-flash-cap-42f6f588f23a
To: Frank Haverkamp <haver@linux.ibm.com>, Arnd Bergmann <arnd@arndb.de>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798028699; l=1941;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=XUEmhwSXbho2k4a1sl43xyOZvj0kIO90go13PdNDJWA=;
 b=tiwEE6Q2GQIJJQ+j2R85QOLu/Mev/v2rKXyD9e00EUKWH82PF+VwuUrL0oVUJxJD8nT7yZQWe
 pZJmV/Wh3nZAzwyx0rIEG/9TdjQoXU18uam2R5zXtUdPHeNBqbjzDap
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The GenWQE character device is created with mode 0666
(genwqe_devnode()), and the GENWQE_SLU_UPDATE ioctl only checks that the
device is the physical function and that the file was opened for
writing. Any user who can open the device can therefore erase and
rewrite either FPGA image partition ('0' or '1') or the VPD area ('v').
The kernel computes the CRC of each block itself, so the data does not
have to be a valid image, and genwqe_update(1) warns that an incorrect
or interrupted update makes the card unusable.

The register write and raw DDCB ioctls of the same driver already
require CAP_SYS_ADMIN. Require it for the flash update as well. The
device mode and every other ioctl, including GENWQE_SLU_READ, are
unchanged, so users of the compression interface are not affected;
genwqe_update and genwqe_vpdupdate need to run with CAP_SYS_ADMIN to
write the flash.

Fixes: eaf4722d4645 ("GenWQE Character device and DDCB queue")
Cc: stable@vger.kernel.org
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
Found by reading the source with LLM assistance; not tested on GenWQE
hardware. I first sent this to security@kernel.org by mistake; Greg
asked for it to go to the public lists.
---
 drivers/misc/genwqe/card_dev.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/misc/genwqe/card_dev.c b/drivers/misc/genwqe/card_dev.c
index 5a07e8403e97..2f58cdf91d38 100644
--- a/drivers/misc/genwqe/card_dev.c
+++ b/drivers/misc/genwqe/card_dev.c
@@ -1150,6 +1150,9 @@ static long genwqe_ioctl(struct file *filp, unsigned int cmd,
 	case GENWQE_SLU_UPDATE: {
 		struct genwqe_bitstream load;
 
+		if (!capable(CAP_SYS_ADMIN))
+			return -EPERM;
+
 		if (!genwqe_is_privileged(cd))
 			return -EPERM;
 

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261223-genwqe-flash-cap-42f6f588f23a

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

