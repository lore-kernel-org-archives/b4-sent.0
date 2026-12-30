From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH net 0/2] net/sched: fix reading of the VLAN tag in
 classifiers
Date: Wed, 30 Dec 2026 15:01:37 +0000
Message-Id: <20261230-tc-vlan-ingress-v1-0-80bb9c34e2b4@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBAFf6W8swvJViT4K+KhjWtdkVWyaRFK/
 92oxxmYWeFSVBzHbkWRRV2f1iDuOuTbYJOQXhqDAx8i94FqpuUxGKlNRdyJ9ymFMXDKsUerXkW
 u+v4dTzCpOP+lz+Ndcv2+sG0fGPclE3gAAAA=
X-Change-ID: 20261230-tc-vlan-ingress-24880b028c13
To: Jamal Hadi Salim <jhs@mojatatu.com>, Jiri Pirko <jiri@resnulli.us>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>
Cc: Simon Horman <horms@kernel.org>, 
 Stephen Hemminger <stephen@networkplumber.org>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>, 
 syzbot+433fcdf30a7bbd08fe2f@syzkaller.appspotmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798642901; l=943;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=Drd2D1N/NuM+b52krUs/9R5m+sA08A4G5njGRi9eT5Q=;
 b=mQpYZwCTp28AaWraD2sK3898tVdypwSlBLYep57md1XSD5b3LasH6PstIN93wLo22w7Xdk5U1
 MhpqGOuMLFDBhpGhr0JwS2Wk8nnV8NKekj5laTWejaC730YY27ge6VW
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

em_meta and cls_flow read the VLAN tag with helpers that are meant for
the transmit path. On ingress these helpers read the network header.

syzbot reported a missing length check in cls_flow. A length check alone
would stop that report, but the wrong header would still be read.

Patch 1 adds a helper for classifiers and uses it in em_meta. Patch 2
uses it in cls_flow.

A reproducer is available to maintainers on request.

---
James Sawyer (2):
      net/sched: em_meta: do not read the VLAN tag from the network header
      net/sched: cls_flow: fix reading of the VLAN tag

 include/net/pkt_cls.h | 24 ++++++++++++++++++++++++
 net/sched/cls_flow.c  |  2 +-
 net/sched/em_meta.c   |  6 ++----
 3 files changed, 27 insertions(+), 5 deletions(-)
---
base-commit: a522a9955927556602df5ed2d8be68cd72531f16
change-id: 20261230-tc-vlan-ingress-24880b028c13

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

