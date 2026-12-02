From: Martin Belanger <martin.nvme.dev@gmail.com>
Subject: [PATCH 7.3.y 0/3] nvme-tcp: consume TLS records without
 application data on a live queue
Date: Wed, 02 Dec 2026 10:56:00 -0500
Message-Id: <20261202-live-stable-7-3-v1-0-a1c81558f118@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QqCQBBFf0XucyPuLmj1K9HDaLM1IRo7JoX47
 635cuFcOGeBSVIxnIsFSWY1HYcM7lCge/BwF9JbZvjK1y4P9ToL2cRtL9RQIMfsjtUp+hgY2Xo
 lifr5Fy9oylB+cd1ve7dP6aathnX9AXDTQ4h6AAAA
X-Change-ID: 20261202-live-stable-7-3-1aa1809f2f3a
To: stable@vger.kernel.org
Cc: kbusch@kernel.org, sagi@grimberg.me, hch@lst.de, 
 martin.nvme.dev@gmail.com, hare@kernel.org, linux-nvme@lists.infradead.org, 
 axboe@kernel.dk
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796227010; l=976;
 i=martin.nvme.dev@gmail.com; s=20261014; h=from:subject:message-id;
 bh=6UrYv+Cuo6Q+WKiAWSJETa4r8l9av7rHSyIgWq3Ngts=;
 b=zcFRolJD86Pvp471jmLeogQU2tZU5vfWZYjuAU/TQ9x6+u2CGIrIecH97bWpoh51njLyHpdjk
 cn0AnzI1qBPCFMIBQmnD09qFL03jkg4PzNwouXan+9AUwFYufIkNNyt
X-Developer-Key: i=martin.nvme.dev@gmail.com; a=ed25519;
 pk=4K+XXetGK35w2LzRRddd/bbHawZU222BN+YZRuSpN+k=
X-Endpoint-Received: by B4 Relay for martin.nvme.dev@gmail.com/20261014 with auth_id=1176
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport of the three patches that failed to apply to 7.3-stable
(FAILED mails of 2026-12-02). Patch 1 had a context conflict next to
nvme_tcp_cpu_queues. Patches 2 and 3 then apply cleanly.

Tested on v7.3.7 with records injected on a live TLS queue:
NewSessionTickets, close_notify and a warning alert no longer start
error recovery, and the data read back matches. A fatal alert and a
KeyUpdate still start error recovery, as upstream.

---
Martin Belanger (3):
      nvme-tcp: use an aligned buffer for the TLS record type
      nvme-tcp: move the TLS record read loop into a helper
      nvme-tcp: consume TLS records without application data

 drivers/nvme/host/tcp.c | 170 ++++++++++++++++++++++++++++++++++++++----------
 1 file changed, 136 insertions(+), 34 deletions(-)
---
base-commit: c75c928bb4af01748aa107d9fb254e7ac79c49a9
change-id: 20261202-live-stable-7-3-1aa1809f2f3a

Best regards,
--  
Martin Belanger <martin.nvme.dev@gmail.com>

