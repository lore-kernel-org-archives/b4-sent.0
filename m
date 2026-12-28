From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Subject: [PATCH 0/4] rpmsg: qcom_smd: Fix GPS stalls on the Fairphone 2
Date: Mon, 28 Dec 2026 15:22:48 +0100
Message-Id: <20261228-smd-rx-fixes-send-v1-0-fe09cb9bc14d@atlr-engineering.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALhwMmsC/z2O3W7CMAyFX6XK9Yxat0lMNU17j4mL/DiQiaYsa
 RES4t2XwjT56vj4fD53UThHLmJs7iLzNZY4pyq6t0a4k0lHhuirFtii6hAJyuQh3yDEGxconDy
 0EqXxXnltnKi5S+anW2Nfh5cuq/1mt2yg7cKawmCzSe60rS4xmezBzmtyDFe9G/4wmX/W2mh5s
 cTEpZhno7F5H/qeyEkHymEPA1IFdENt02HwCvfVUp/HycTzzs3Tx//bKqa4jA1pq/ZaShd834Y
 WKdQhRKNDx4ao7VXQnkgcHo9fQJ2BOyYBAAA=
X-Change-ID: 20261228-smd-rx-fixes-send-0525add6d7ac
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Stephan Gerhold <stephan@gerhold.net>, 
 Olivier Pinard <olivierpinard92@gmail.com>, 
 linux-remoteproc@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798467768; l=2234;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=XsDfgxxsWlBmbodMIIHzoz1AW1Mkh3gzpvj7zkIuvS0=;
 b=OK0RAp0PaJ+/9ylOM/XtqzpsHlx4bPvl62776uKJMXOE6wJvb3Uup3jDI3TQVSqxXOB9E35ra
 RCgeFD/XHFjCT16G6E8VfBhLZDmPJaz/IIxV4bnMpHROVBS7RJh6JFU
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On the Fairphone 2, GPS over /dev/wwan0qmi0 stops working after a while.
The port stays dead until it is closed and opened again.

There are two causes:

- The modem fills the fifo and waits for us to say that we have read it.
  We set that flag in the wrong place, so the modem waits forever.
  Patch 2 fixes this.
- The modem sends messages of up to 1197 bytes, but the fifo is only 1024
  bytes. The driver waits for the whole message, which never fits.
  Patch 4 reads it in pieces.

I found two more bugs on the way:

- Closing the port while data arrives can crash the kernel. Patch 1 fixes
  this.
- A wrong message size of 2 GiB or more is not rejected. Patch 3 fixes
  this.

This series needs Olivier Pinard's patch first:

https://lore.kernel.org/r/43388c5c-6c23-428d-b14d-012fd629c5c6@gmail.com

Tested on a Fairphone 2 with next-20261221: small and large messages,
4 minutes of GPS, closing the port and crashing the modem while data
arrives, and running out of memory. The port worked again after each
test, and SLUB debug and KFENCE reported nothing. I had to force the bugs
of patches 1 and 3, they are too rare to wait for.

Not fixed here: if a message has a wrong size, the driver still reads the
data after it as part of that message. If the modem closes the port in
the middle of a message, old data can still be read.

Assisted by Claude to find the bugs and write the fixes.

Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
Alexandre Rapaille (4):
      rpmsg: qcom_smd: Close the channel under recv_lock
      rpmsg: qcom_smd: Set fTAIL in our half of the channel info
      rpmsg: qcom_smd: Make the packet size unsigned
      rpmsg: qcom_smd: Receive packets larger than the fifo

 drivers/rpmsg/qcom_smd.c | 108 ++++++++++++++++++++++++++++++++++++++---------
 1 file changed, 87 insertions(+), 21 deletions(-)
---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261228-smd-rx-fixes-send-0525add6d7ac
prerequisite-message-id: <43388c5c-6c23-428d-b14d-012fd629c5c6@gmail.com>
prerequisite-patch-id: 945514a0dfc33ac0ab5c7e4822a9ce7f5339b397

Best regards,
--  
Alexandre Rapaille <arapaille@atlr-engineering.com>

