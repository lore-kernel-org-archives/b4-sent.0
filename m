From: =?utf-8?q?St=C3=A9phane_Grosjean?= <s.grosjean@peak-system.fr>
Date: Thu, 17 Dec 2026 15:01:01 +0100
Subject: [PATCH v12 15/15] can: peak_usb: don't send uninitialized heap
 bytes to the device
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261217-canfd_check_channel_idx-v12-15-adc1da3ca7b8@peak-system.fr>
References: <20261217-canfd_check_channel_idx-v12-0-adc1da3ca7b8@peak-system.fr>
In-Reply-To: <20261217-canfd_check_channel_idx-v12-0-adc1da3ca7b8@peak-system.fr>
To: Marc Kleine-Budde <mkl@pengutronix.de>, 
 Vincent Mailhol <mailhol@kernel.org>, 
 Wolfgang Grandegger <wg@grandegger.com>, 
 =?utf-8?q?St=C3=A9phane_Grosjean?= <s.grosjean@peak-system.fr>, 
 Dan Carpenter <error27@gmail.com>, Lukas Magel <lukas.magel@posteo.net>
Cc: linux-can@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Tristan Madani <tristmd@gmail.com>, 
 Tristan Madani <tristan@talencesecurity.com>, 
 =?utf-8?q?Stefan_G=C3=BCnther?= <stefangun@pm.me>, 
 Joas Antonio dos Santos <joasantonio108@gmail.com>, stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797516061; l=2634;
 i=s.grosjean@peak-system.fr; s=20261020; h=from:subject:message-id;
 bh=UWCT8NhmJd4cOwcHhbyh50ryfAnwib+eIGro1v6zjtA=;
 b=4y+dCz31qD6HLHSC8j16rDBpn2KLlQSewx2iXXRJBQHXK249FrGo0ARYKsQGHy+Cwc5NqK2wz
 BvrxuBTcXxGBwrB4iwlOVc0UFoarzq21hdwcDy1adpteFMtu5+ArzvB
X-Developer-Key: i=s.grosjean@peak-system.fr; a=ed25519;
 pk=bP7QV2zvvAKAfConZlUOGKGEcXL64SNUpVUm++Ai+/c=
X-Endpoint-Received: by B4 Relay for s.grosjean@peak-system.fr/20261020 with auth_id=1250
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

peak_usb_restart() allocates the buffer of the asynchronous restart
command with kmalloc(), and lets the dev_restart_async() callback of
the adapter build the command in it. None of these callbacks fills the
whole part of the buffer that it sends to the device:

- pcan_usb_restart_async() sets 3 of the PCAN_USB_CMD_LEN (16) bytes
  that it sends;
- pcan_usb_pro_restart_async() builds an 8-byte message, but sends the
  whole PCAN_USB_MAX_CMD_LEN (32) bytes buffer;
- pcan_usb_fd_build_restart_cmd() leaves the unused field of
  struct pucan_wr_err_cnt and the args of the final struct
  pucan_command unset.

Uninitialized heap bytes are thus sent to the device each time a
channel is restarted after bus off.

peak_usb_start() also allocates the TX URB buffers with kmalloc(), and
every TX URB sends its whole buffer: 64 bytes for the PCAN-USB and the
PCAN-USB Pro, 512 bytes for the PCAN-USB FD family. The dev_encode_msg()
callbacks only write the message they build at the start of it (and
pcan_usb_fd_encode_msg() leaves some of its fields unset), so the first
frames sent after a channel is opened carry uninitialized heap bytes
too.

Allocate these buffers with kzalloc(), so that the unset bytes are
zero, as for the command buffers of the driver.

Found while checking the other adapters for the uninitialized command
bytes reported by Sashiko AI review. The TX buffers were pointed out by
a review of this series with an LLM assistant.

Fixes: bb4785551f64 ("can: usb: PEAK-System Technik USB adapters driver core")
Cc: stable@vger.kernel.org
Signed-off-by: Stéphane Grosjean <s.grosjean@peak-system.fr>
---
 drivers/net/can/usb/peak_usb/pcan_usb_core.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/net/can/usb/peak_usb/pcan_usb_core.c b/drivers/net/can/usb/peak_usb/pcan_usb_core.c
index c0645ac3b192..73a31dea0f14 100644
--- a/drivers/net/can/usb/peak_usb/pcan_usb_core.c
+++ b/drivers/net/can/usb/peak_usb/pcan_usb_core.c
@@ -511,7 +511,7 @@ static int peak_usb_start(struct peak_usb_device *dev)
 			break;
 		}
 
-		buf = kmalloc(dev->adapter->tx_buffer_size, GFP_KERNEL);
+		buf = kzalloc(dev->adapter->tx_buffer_size, GFP_KERNEL);
 		if (!buf) {
 			usb_free_urb(urb);
 			err = -ENOMEM;
@@ -733,7 +733,7 @@ static int peak_usb_restart(struct peak_usb_device *dev)
 		return -ENOMEM;
 
 	/* also allocate enough space for the commands to send */
-	buf = kmalloc(PCAN_USB_MAX_CMD_LEN, GFP_ATOMIC);
+	buf = kzalloc(PCAN_USB_MAX_CMD_LEN, GFP_ATOMIC);
 	if (!buf) {
 		usb_free_urb(urb);
 		return -ENOMEM;

-- 
2.53.0

