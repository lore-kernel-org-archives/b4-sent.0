From: Martin Belanger <martin.nvme.dev@gmail.com>
Subject: [PATCH 6.18.y 0/3] nvme-tcp: consume TLS records without
 application data on a live queue
Date: Wed, 02 Dec 2026 10:57:13 -0500
Message-Id: <20261202-live-stable-6-18-v1-0-95135e33ab0d@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QqCQBBFf0XucyONxLL1K9HD7jrWhFjsqBTiv
 7fay4Vz4ZwFJlnFcKkWZJnV9DUU4EOF9AjDXUjbwmiOjeMy1OssZGOIvZAj9tSeupB84Hj2EUV
 7Z+n0syevcDX7+ovb/7cpPiWNWw/r+gPoQxCSfAAAAA==
X-Change-ID: 20261202-live-stable-6-18-d4fac8a1b98b
To: stable@vger.kernel.org
Cc: martin.nvme.dev@gmail.com, hch@lst.de, linux-nvme@lists.infradead.org, 
 axboe@kernel.dk, hare@kernel.org, kbusch@kernel.org, sagi@grimberg.me
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796227035; l=980;
 i=martin.nvme.dev@gmail.com; s=20261014; h=from:subject:message-id;
 bh=oZVK8GaHOsc3KE6PllsvB2+iY1mmz3RTssCk9N0FNTU=;
 b=k5scxWjF0mJfjTgJzmkhS3nSydV1hvSdKX8YBsb6v6t0XgUTm/EaYigWwyfn1RG+OPW8JK8pO
 W5mTbvZzM0mBtOIG4LArsw1FLSlHVmUUmi/Yg2EnwfjbFw/avoCTogR
X-Developer-Key: i=martin.nvme.dev@gmail.com; a=ed25519;
 pk=4K+XXetGK35w2LzRRddd/bbHawZU222BN+YZRuSpN+k=
X-Endpoint-Received: by B4 Relay for martin.nvme.dev@gmail.com/20261014 with auth_id=1176
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport of the three patches that failed to apply to 6.18-stable
(FAILED mails of 2026-12-02). Patch 1 had a context conflict next to
nvme_tcp_cpu_queues. Patches 2 and 3 then apply cleanly.

Tested on v6.18.66 with records injected on a live TLS queue:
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
base-commit: 2c7bb1d0212c23234a9f85123eb7a36eecc76776
change-id: 20261202-live-stable-6-18-d4fac8a1b98b

Best regards,
--  
Martin Belanger <martin.nvme.dev@gmail.com>

