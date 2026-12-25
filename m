From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH rdma-next v2 0/4] RDMA/siw: complete each READ exactly once
 on error and close
Date: Fri, 25 Dec 2026 17:34:55 +0000
Message-Id: <20261225-siw-reject-hdr-v2-0-f1aee2357498@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNzQ6CMBCEX4Xs2SW0AYKefA/DYdsuUoxguvyG8
 O4Cnj1OZr75VhAOngVu0QqBRy++a/egLxHYmtono3d7Bp3oXGmdovgJAzdse6xdQJVqUximjJS
 FHfoErvx8Hj4guDdhy3MP5a+SwRzkcXiMay99F5ZTPqoT+ecZFSZ4LVyVFcZRTtW9oTeL0LRwi
 G0XDy8ot237Au32v6jRAAAA
X-Change-ID: 20261224-siw-reject-hdr-142b8bea5a1c
To: Bernard Metzler <bernard.metzler@linux.dev>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: Michael Bommarito <michael.bommarito@gmail.com>, 
 linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798220098; l=2645;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=gV7C4mSNSmf7MZ9SHdecf8WwQLQ1dgAQjmYMRDFktew=;
 b=rMZT3t4X4Rc21+UQWoVG9DUteywtE6BM8gdVgqwiflHEGJPNjiVXibFYhjBm9dgnkfvWHs69k
 8+dkQuXFVQoAhGq3Be5wwSTl+YlZOKw5OQ1EPBl1ITf1pNBS8OPjpnK
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After an error, siw can complete one RDMA READ twice, or leave a READ without
a completion. With nvmet-rdma the first corrupts memory and the second leaves
a release worker waiting forever in nvmet_sq_destroy(). A peer can cause both
before it is accepted as a host.

Patches 1 and 2 stop the second completion. A peer gets it by sending a
header that siw_get_hdr() rejects while another message is unfinished.
Patches 3 and 4 complete the READs that are left behind when an earlier READ
fails or the connection is closed. Patch 3 needs patch 1.

Tested on a 7.4 kernel with KASAN, using a raw iWARP peer and nvmet-rdma on
siw. Without the series, both double completions give a use-after-free and a
double free. With it there are no reports, and 10 of 10 complete READs still
work. When the peer fails one READ while a second one is outstanding, this
many connections left a stuck worker:

  mainline 82b2a2eebc     3 of 3
  Ubuntu 7.0.0-56         5 of 5 (no KASAN)
  patches 1-3             4 of 18
  all patches             0 of 19

The double completion was also reproduced between two machines on an Ubuntu
7.0 kernel. There the peer needs a read depth of 1 and two commands, because
siw_sq_flush() was only called with a pending transmit before commit
eac80b6c55ca ("RDMA/siw: Flush the ORQ when CLOSING or TERMINATE moves to
ERROR").

The reproducer is not posted here. I can send it privately to a maintainer.

---
Changes in v2:
- Merge the series "RDMA/siw: flush all outstanding READs on error and
  close" as patches 3 and 4. I had called the two series independent; that
  was wrong, patch 3 needs patch 1 (Sashiko).
- Patches 3 and 4: update the changelogs for the new order. No code changes.
- Retest the combined series.
- v1 of patches 3 and 4: https://patch.msgid.link/20261224-siw-flush-reads-v1-0-b850c41c4194@jamessawyer.co.uk
- Link to v1: https://patch.msgid.link/20261224-siw-reject-hdr-v1-0-98df58bda6af@jamessawyer.co.uk

---
James Sawyer (4):
      RDMA/siw: Complete the interrupted message, not the rejected header
      RDMA/siw: Check mpa_len before switching the receive context
      RDMA/siw: Advance the ORQ when a READ completes in error
      RDMA/siw: Flush outstanding work when closing the connection

 drivers/infiniband/sw/siw/siw_qp.c    |  4 +++-
 drivers/infiniband/sw/siw/siw_qp_rx.c | 44 +++++++++++++++++++++--------------
 2 files changed, 29 insertions(+), 19 deletions(-)
---
base-commit: 3e89eb91d933d52e6d160df46d26516103537b7d
change-id: 20261224-siw-reject-hdr-142b8bea5a1c

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

