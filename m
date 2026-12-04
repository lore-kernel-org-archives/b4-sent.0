From: "Bin Luo (University of Electronic Science and Technology of China)" <luob87709@gmail.com>
To: Stanislaw Gruszka <stf_xl@wp.pl>
Cc: Johannes Berg <johannes@sipsolutions.net>, 
 linux-wireless@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH wireless v3 0/2] wifi: rt2x00: fix TX queue flush and
 TX_STA_FIFO teardown
Date: Fri, 04 Dec 2026 14:06:47 +0800
Message-ID: <20261204060647.476-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796364407; l=1218;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=iGTfcTt70MnuRB6TiSsejqC0AG6+YmaE8WjQ6cOrDP8=;
 b=roJMjrJ2FqRY+DVGx/vUar7UifVYyVDz2ls5u4dtiUuM7e3rESEU9YKtG5XF83Wx1u+xGJ6ZA
 Zg1EBWt2wQYCetGuF8jKfmkeGR+PXRUG/eRwgaC+CMxRw5htde6FdwF
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This v3 resends the v2 series cleanly via b4 web relay (v2 was
line-wrapped by Gmail and failed to apply on Patchwork); there are no
code changes from v2.

Per Stanislaw Gruszka's review on v1:
1. Patch 1/2 sets DEVICE_STATE_FLUSHING in rt2x00queue_flush_queues()
   so pending TX entries time out within 50 ms and drain cleanly during
   disable_radio() before work/timer cancellation.
2. Patch 2/2 guards TX_STA_FIFO URB resubmission on non-zero status and
   teardown in rt2800usb and kills anchored URBs after stopping work and
   timers in rt2x00usb_uninitialize().

The QEMU dummy_hcd + raw_gadget RT2872 test harness is available at:
  https://gist.github.com/1121984919/2193f0ccb5af3539e96d55e5d43728fb

Bin Luo (University of Electronic Science and Technology of China) (2):
  wifi: rt2x00: set DEVICE_STATE_FLUSHING in rt2x00queue_flush_queues()
  wifi: rt2x00: prevent TX_STA_FIFO URB resubmission on error and teardown

 drivers/net/wireless/ralink/rt2x00/rt2800usb.c   | 24 ++++++++++++++----------
 drivers/net/wireless/ralink/rt2x00/rt2x00queue.c |  4 ++++
 drivers/net/wireless/ralink/rt2x00/rt2x00usb.c   |  2 +-
 3 files changed, 19 insertions(+), 11 deletions(-)
-- 
2.43.0

