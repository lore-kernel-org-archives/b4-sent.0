From: Martin Belanger <martin.nvme.dev@gmail.com>
Subject: [PATCH 6.12.y 0/3] nvme-tcp: consume TLS records without
 application data on a live queue
Date: Wed, 02 Dec 2026 10:57:28 -0500
Message-Id: <20261202-live-stable-6-12-v1-0-588eb088119f@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QqCQBBFf0XucyPuIMvWr0QPujvVhFjsmCTiv
 7vVy4Vz4ZwVJlnFcKpWZJnV9DkWcIcK8d6NNyFNhcENe1eGBp2FbOr6QciTY0qBW27CMbUxoGi
 vLFf9/JJn+NpxveDy/+3dPyRO3x62bQePIIm8fAAAAA==
X-Change-ID: 20261202-live-stable-6-12-d8242089d4c8
To: stable@vger.kernel.org
Cc: hare@kernel.org, martin.nvme.dev@gmail.com, sagi@grimberg.me, 
 axboe@kernel.dk, kbusch@kernel.org, linux-nvme@lists.infradead.org, 
 hch@lst.de
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796227050; l=1121;
 i=martin.nvme.dev@gmail.com; s=20261014; h=from:subject:message-id;
 bh=mTGlu9rSYrUXTY8TpF5+4VW2vMWMZ33iTsDY6Zr3wYQ=;
 b=iHKlYiP1FvbadSMTo5IsAG5OxQHezQYF71LpEvFlpu75n3sjcL50IHErnLMyIg5BGEvKz5duK
 sFlP9ReVl+WBMFosPIc+OWETGIoeQ3sibbidQxCpTu3nJ6ub9YK2f++
X-Developer-Key: i=martin.nvme.dev@gmail.com; a=ed25519;
 pk=4K+XXetGK35w2LzRRddd/bbHawZU222BN+YZRuSpN+k=
X-Endpoint-Received: by B4 Relay for martin.nvme.dev@gmail.com/20261014 with auth_id=1176
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport of the three patches that failed to apply to 6.12-stable
(FAILED mails of 2026-12-02). Patch 1 had a context conflict next to
nvme_tcp_cpu_queues. Patches 2 and 3 then apply cleanly.

On 6.12, patch 3 also adds the TLS_HANDSHAKE_KEYUPDATE define, which
came with 0471b1093e3a in 6.14.

Tested on v6.12.120 with records injected on a live TLS queue:
NewSessionTickets, close_notify and a warning alert no longer start
error recovery, and the data read back matches. A fatal alert and a
KeyUpdate still start error recovery, as upstream.

---
Martin Belanger (3):
      nvme-tcp: use an aligned buffer for the TLS record type
      nvme-tcp: move the TLS record read loop into a helper
      nvme-tcp: consume TLS records without application data

 drivers/nvme/host/tcp.c | 170 ++++++++++++++++++++++++++++++++++++++----------
 include/net/tls.h       |   2 +
 2 files changed, 138 insertions(+), 34 deletions(-)
---
base-commit: fa3ff5a9ce6f5ada4510bda0d8b891018a0be4b7
change-id: 20261202-live-stable-6-12-d8242089d4c8

Best regards,
--  
Martin Belanger <martin.nvme.dev@gmail.com>

