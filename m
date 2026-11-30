From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.1.y v2 0/2] nvme-tcp: sanitize request list handling
Date: Mon, 30 Nov 2026 00:14:00 +0000
Message-Id: <20261130-nvme-r2t-61v2-v2-0-bcb5d92ced96@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAMi/DGsC/1WNzQ7CIBCEX6XZs1u7WNH4KsYDP6vFKBhAomn67
 oKePM6XmW9mSBwdJzh0M0QuLrngaxCrDsyk/IXR2ZpBDEISbQb05c4YRUZJReBodqPaWiWI9lA
 3j8hn9/r6jiB76t9w+uH01Fc2ublaUavEqKPyZmoosbc5hBs2vv77gGX5AD0B0R2mAAAA
X-Change-ID: 20261130-nvme-r2t-61v2-4c74a5da2118
To: stable@vger.kernel.org
Cc: Hannes Reinecke <hare@kernel.org>, Sagi Grimberg <sagi@grimberg.me>, 
 Christoph Hellwig <hch@lst.de>, Keith Busch <kbusch@kernel.org>, 
 Jens Axboe <axboe@fb.com>, linux-nvme@lists.infradead.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795997640; l=1108;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=HCJlug75gBOep6bH5yTTHWPHwLvqCnMVv1lWcHCmX3M=;
 b=ZOikphyCev+ryv4H8/hzdNRuqHTICQ1hSS0fnwmI6+Vi6vX0DkCK6MFdasDjzJeAyVCwBSryv
 VyK99lyo6cXDQnUS0z/C6XlmZEDbdJ3b7CNLB++2vfcarq3AWgPz4Qt
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This 6.1.y series replaces v1 at
<20261128-nvme-r2t-61-v1-1-2c1875964e5c@certik.com> per Sasha Levin.
v1 open-coded the llist node helpers; this version backports the llist
prerequisite first and then applies the NVMe/TCP fix in the same form
6.6.y carries, so 6.1.y matches 6.6.y.

Changes in v2:
 - Add the llist helper prerequisite as patch 1/2 ("llist: add
   interface to check if a node is on a list.") instead of open-coding
   init_llist_node() and llist_on_list().
 - Apply the NVMe/TCP fix with only the 6.1.y three-argument
   nvme_tcp_queue_request() context difference, matching 6.6.y.

---
Hannes Reinecke (1):
      nvme-tcp: sanitize request list handling

NeilBrown (1):
      llist: add interface to check if a node is on a list.

 drivers/nvme/host/tcp.c | 15 ++++++++++++++-
 include/linux/llist.h   | 42 ++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 56 insertions(+), 1 deletion(-)
---
base-commit: 1ca1436ccc68275d0b43b6a730b3940fcc46b7c2
change-id: 20261130-nvme-r2t-61v2-4c74a5da2118

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

