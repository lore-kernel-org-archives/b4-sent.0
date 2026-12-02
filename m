From: Felix Huang <akafelixab@gmail.com>
Subject: [PATCH 0/2] kfifo: extend KUnit coverage
Date: Tue, 01 Dec 2026 22:17:20 -0500
Message-Id: <20261201-kfifo-kunit-tests-v1-0-8d2a4ff45ad4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB1IUiymVxEXJk50FKJkYimId
 29ql2/x/wlCiUngVZ2Q6M3CWyzQdQV+HuJEyGMxGGWe2iiNa+Cw4XpEzphJsqB14+DMwzW29VC
 6PVHgz/3s+r/lcAv5/BvBdX0BKvBRHHUAAAA=
X-Change-ID: 20261201-kfifo-kunit-tests-9bdab23b598c
To: linux-kernel@vger.kernel.org, Felix Huang <akafelixab@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796181444; l=791;
 i=akafelixab@gmail.com; s=20261128; h=from:subject:message-id;
 bh=P63doeWZju/3/lmSFPXs74NeVtri1kr/Pb4fvs72sBA=;
 b=HgkEspBttbsgjejq9P4yAARBc+g0LKLWPStyfujHdRXw8PHvKz1sc0j7nT9PDoYEgKF2jFS+F
 8nzdw/mTlTCDJFmWimwCOCZi+WsI+dpIx3KjqQJgZ6XVWy36XL98ipV
X-Developer-Key: i=akafelixab@gmail.com; a=ed25519;
 pk=Axl3BM1UWa+m0/AWcEhRIdIk/WY9FnY4wZkyQn64uVY=
X-Endpoint-Received: by B4 Relay for akafelixab@gmail.com/20261128 with auth_id=1670
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The first patch cleans up the existing kfifo KUnit tests without
changing their behavior.

The second patch checks that kfifo_avail() reports the expected free
space before and after a write and after a reset. It also checks that
a full FIFO rejects a write and accepts one after an element is read.

Signed-off-by: Felix Huang <akafelixab@gmail.com>
---
Felix Huang (2):
      kfifo: clean up KUnit test style
      kfifo: add tests for kfifo_avail and full-FIFO behavior

 lib/tests/kfifo_kunit.c | 97 ++++++++++++++++++++++++++++++++++++++-----------
 1 file changed, 76 insertions(+), 21 deletions(-)
---
base-commit: 693c2e04e3f1d4c59af236e1211b7b8cb165a790
change-id: 20261201-kfifo-kunit-tests-9bdab23b598c

Best regards,
--  
Felix Huang <akafelixab@gmail.com>

