From: Vincent Jardin <vjardin@free.fr>
Subject: [PATCH iproute2-next v2 0/2] ip: support LISP (RFC 9300) tunnel
 devices
Date: Tue, 08 Dec 2026 02:52:03 +0100
Message-Id: <20261208-iproute2-lisp-v2-0-2351d992fa39@free.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAMNiF2sC/3WNwQ6CMBBEf4Xs2Zp20VY8+R+GA8JWNjGl2WKDI
 fy7DQdvHifz5s0KiYQpwbVaQShz4imUgIcK+rELT1I8lAyo0RqDTnGU6T0TqhenqGzddM2J0Hm
 qoWyikOdl993hhwZaZmhLPXKaJ/nsb9ns0B9xNkqrwV+oM+786LW9eSE6eoF227Yv2NlCMLcAA
 AA=
To: David Ahern <dsahern@kernel.org>, 
 Stephen Hemminger <stephen@networkplumber.org>
Cc: netdev@vger.kernel.org, Matthieu Baerts <matttbe@kernel.org>, 
 Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796694730; l=1860;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=+O8/Vat1OKD5nPkOX66oIkmYEVwaab0em72qZCmIFh8=;
 b=+qh619pkk2gVIq1SWVzL3kvm+pWfWcoITWYl/lnalVfypYkC61u0257RttibchfDBNO2kzVE8
 akrKiA98m3yAF9D1k/4po2n72UNYOysNZEi7hA/aidnftCL6uO0rjaF
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds the lisp link type to ip, for the LISP (RFC 9300)
tunnel devices of the kernel series
  "lisp: add a LISP (RFC 9300) tunnel device"
posted for net-next:

  https://lore.kernel.org/r/20261202-for-upstream-lisp-v1-v3-0-5106ead913fd@free.fr

The purpose of this serie is to support the selftest of the kernel:

  https://lore.kernel.org/all/8707e3b0-c948-44ea-8afc-d33387925173@kernel.org/

A LISP device carries the packets of an instance ID, or of the
instance IDs that have no device when it collects metadata. The routing
locators of a destination come from the encapsulation of its route or
of its nexthop, which ip already sets: the series only adds the device.

  ip link add link wan name lisp101 type lisp id 101 local 192.0.2.1
  ip -6 nexthop add id 1 encap ip dst 198.51.100.1 dev lisp101
  ip route add 10.2.0.0/24 vrf site nhid 1

Patches:
- patch 1 link type, with its manual page
- patch 2 test

---
Changes in v2:
- ip: print "local" label without the color (Stephen Hemminger)
- Drop uAPI header patch
- testsuite: remove blank line at the end of the test
- Rebase on iproute2-next
- Link to v1: https://lore.kernel.org/r/20261127-iproute2-lisp-v1-0-df8ea175bc06@free.fr

---
Vincent Jardin (2):
      ip: add the lisp link type
      testsuite: add test for lisp

 ip/Makefile                             |   2 +-
 ip/iplink.c                             |   2 +-
 ip/iplink_lisp.c                        | 140 ++++++++++++++++++++++++++++++++
 man/man8/ip-link.8.in                   |  66 +++++++++++++++
 testsuite/tests/ip/link/add_type_lisp.t |  58 +++++++++++++
 5 files changed, 266 insertions(+), 2 deletions(-)
---
base-commit: 06b62d179bbb5b62cba965dcda48a613dbc59416
change-id: 20261127-iproute2-lisp-639a94e27fe3

Best regards,
-- 
Vincent Jardin <vjardin@free.fr>

