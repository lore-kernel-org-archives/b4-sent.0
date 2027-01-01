From: James Sawyer <james@jamessawyer.co.uk>
Subject: [PATCH net v2 0/2] net/sched: fix reading of the VLAN tag in
 classifiers
Date: Fri, 01 Jan 2027 01:04:20 +0000
Message-Id: <20270101-tc-vlan-ingress-v2-0-5f32b2606252@jamessawyer.co.uk>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WNSw6CMBCGr2Jm7ZB2IAZdeQ/Doq0jFLWYtlQJ4
 e4WXLv8n98Mgb3lAKfdDJ6TDXZwWdB+B6ZTrmW016yBBB0klQKjwfRQDq1rPYeAVNW10IJqI0v
 Iq5fnm/1sjxdwHKH5mWHUPZu4fq21zoY4+GnjJrmV/yKSRIEZoo+mrJh0de7VMwfqPbEvzFCMd
 2iWZfkCh2C2Ss0AAAA=
X-Change-ID: 20261230-tc-vlan-ingress-24880b028c13
To: Jamal Hadi Salim <jhs@mojatatu.com>, Jiri Pirko <jiri@resnulli.us>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>
Cc: Simon Horman <horms@kernel.org>, 
 Vineet Thakran <vineet789thakran@gmail.com>, 
 Stephen Hemminger <stephen@networkplumber.org>, netdev@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>, 
 syzbot+433fcdf30a7bbd08fe2f@syzkaller.appspotmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798765464; l=1469;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=eZ1fAS6YtticauvFNWJ8eid47y4/MqYgUhYqXb2Mjr8=;
 b=2NuyXoAYsHHRXM+ytngVTr7vxOV/eHfUryJ/DqK+wvDOWCGBFWg8G8bEotfTkrb23yF0sL36p
 BJS75izArQqCqT0ERETWerWcUBFknSDiqxiCjyrV9Iz/oVM7ixGYo8N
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
Changes in v2:
- Do not look at skb->protocol. In v1, a frame with a tag in the payload and
  the protocol of the inner packet was treated as untagged. This happens on
  egress, for example with packet sockets (netdev-bot+sashiko).
- Do not read a tag on devices without an Ethernet header (netdev-bot+sashiko).
- Correct the commit messages.
- Not carried over: Vineet's tags, because the code changed.
- Link to v1: https://patch.msgid.link/20261230-tc-vlan-ingress-v1-0-80bb9c34e2b4@jamessawyer.co.uk

---
James Sawyer (2):
      net/sched: em_meta: do not read the VLAN tag from the network header
      net/sched: cls_flow: fix reading of the VLAN tag

 include/net/pkt_cls.h | 31 +++++++++++++++++++++++++++++++
 net/sched/cls_flow.c  |  2 +-
 net/sched/em_meta.c   |  6 ++----
 3 files changed, 34 insertions(+), 5 deletions(-)
---
base-commit: 32e1a480465c3651c2afcf064910df15726ba5c6
change-id: 20261230-tc-vlan-ingress-24880b028c13

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

