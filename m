From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH rdma-next 0/2] RDMA/siw: do not complete a READ twice after
 a rejected header
Date: Thu, 24 Dec 2026 12:50:30 +0000
Message-Id: <20261224-siw-reject-hdr-v1-0-98df58bda6af@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMzQrCQAwGX6XkbMANVcRXEQ/782kjuEpStVD67
 m71OAwzMzlM4XTsZjK81fVRG4RNR3mI9QrW0phkK/sg0rPrhw035JGHYhx6SYeEuIshU4uehot
 Ov+GJrNwjV0wjnf/KX2kt1yEtyxfay+AjfQAAAA==
X-Change-ID: 20261224-siw-reject-hdr-142b8bea5a1c
To: Bernard Metzler <bernard.metzler@linux.dev>, 
 Jason Gunthorpe <jgg@ziepe.ca>, Leon Romanovsky <leon@kernel.org>
Cc: Michael Bommarito <michael.bommarito@gmail.com>, 
 linux-rdma@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798116635; l=1354;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=naZjRQLfbK/j/vdV6H2a1eP7hHlyEzY0An71dWp/cTk=;
 b=zHVCj73eKYXx0F6Dz49059HXZVkSfDhhAp+ldeGdd7N5GaDd9uCAlqCz8cj89mypk3kP1rjm0
 0h6TxMMCUWyCwa5JQTINXunR7vnaAEKBjJkZxRrgv+Qq8i6/u/iZVyF
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A peer can make siw complete one RDMA READ twice by sending a header that
siw_get_hdr() rejects while another message is unfinished. With nvmet-rdma
this corrupts memory, and the peer does not need to be an allowed host.
There are two ways to get there, one per patch.

Tested on mainline commit 82b2a2eebc with KASAN, using a raw iWARP peer and
nvmet-rdma on siw. Both cases gave a use-after-free and a double free before
the series and no reports after it. Complete READs still work.

The first case was also reproduced between two machines on an Ubuntu 7.0
kernel. There the peer needs a read depth of 1 and two commands, because
siw_sq_flush() was only called with a pending transmit before commit
eac80b6c55ca ("RDMA/siw: Flush the ORQ when CLOSING or TERMINATE moves to
ERROR").

The reproducer is not posted here. I can send it privately to a maintainer.

---
James Sawyer (2):
      RDMA/siw: Complete the interrupted message, not the rejected header
      RDMA/siw: Check mpa_len before switching the receive context

 drivers/infiniband/sw/siw/siw_qp_rx.c | 36 ++++++++++++++++++-----------------
 1 file changed, 19 insertions(+), 17 deletions(-)
---
base-commit: 3e89eb91d933d52e6d160df46d26516103537b7d
change-id: 20261224-siw-reject-hdr-142b8bea5a1c

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

