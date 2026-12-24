From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH rdma-next 0/2] RDMA/siw: flush all outstanding READs on
 error and close
Date: Thu, 24 Dec 2026 13:32:09 +0000
Message-Id: <20261224-siw-flush-reads-v1-0-b850c41c4194@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QrCMAwAf2Xk2cBayhR/RXzo2mSLaJVk08HYv
 1vd43HcrWCkQgbnZgWlt5g8SwV3aCCNsQyEkiuDb33nvA9o8kG+zzaiUsyGoeNwbGNiPjmo1Uu
 JZfkfL6D5EbHQMsF1Vzb3N0rT7wjb9gVh7KjdfgAAAA==
X-Change-ID: 20261224-siw-flush-reads-46f470acff81
To: Bernard Metzler <bernard.metzler@linux.dev>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798119132; l=1497;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=odh+fhlG0dDoy4d+hBm3QVXPGVd+KblXoUui9i9SrPM=;
 b=pE6WO/vN8y0XTnaqhppHRzkC3LETA4BuD32iJdwN72BIcHu0m0QXzEj59P5YJm8qtzL0KBg+k
 ROuIBFBe3skCQzoC/MDDudbMqPypsO60lRsbPY+HsKTztrlztG7C9/u
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An RDMA READ that waits for its response can be left without a completion
when an earlier READ fails, or when the connection is closed. nvmet-rdma
then waits forever in nvmet_sq_destroy(). A peer can cause this before it is
accepted as a host, and one worker is lost per connection.

There are two causes, one per patch. Both patches are needed.

Tested with a raw iWARP peer and nvmet-rdma on siw. The peer fails one READ
while a second one is outstanding. All kernels except the Ubuntu one had
KASAN enabled. Connections that left a stuck worker:

  mainline 82b2a2eebc     3 of 3
  Ubuntu 7.0.0-56         5 of 5
  patch 1 only            8 of 20
  both patches            0 of 20

Complete READs still work.

I found this while testing the series below. The two series are independent
and apply in either order.

Link: https://lore.kernel.org/r/20261224-siw-reject-hdr-v1-0-98df58bda6af@jamessawyer.co.uk

The reproducer is not posted here. I can send it privately to a maintainer.

---
James Sawyer (2):
      RDMA/siw: Advance the ORQ when a READ completes in error
      RDMA/siw: Flush outstanding work when closing the connection

 drivers/infiniband/sw/siw/siw_qp.c    | 4 +++-
 drivers/infiniband/sw/siw/siw_qp_rx.c | 8 +++++++-
 2 files changed, 10 insertions(+), 2 deletions(-)
---
base-commit: 3e89eb91d933d52e6d160df46d26516103537b7d
change-id: 20261224-siw-flush-reads-46f470acff81

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

