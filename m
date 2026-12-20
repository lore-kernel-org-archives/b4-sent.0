From: Vincent Jardin <vjardin@free.fr>
Subject: [PATCH RFC v7 0/5] lisp: add a LISP (RFC 9300) tunnel device
Date: Sun, 20 Dec 2026 23:41:52 +0100
Message-Id: <20261220-for-upstream-lisp-v1-v7-0-5a9c59f1870e@free.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIALBZKGsC/33QzWrEIBAA4FdZPNfiqPGnp0KhD7DX0oPRsSu0m
 6C7oWXJu3eayyaHFGRg/r4Bb6xhLdjY0+HGKk6lleFMiX04sHgK5w/kJVHOpJAGQBqeh8qvY7t
 UDF/8s7SRT8B7bUM03iWaYrQ6Vszle2Hf2PH1hb1T8VTaZag/y6kJltb/Kj3BrXIy6D7m5PvnX
 BEfc124Sa4Jt0NIIoxDZ7SPCpPcEupOUNghFBEdCIMheVA5bQm9IgB2CE2Ehmg7IQFzwC3RrQm
 1Q3REeAE9OBsggdsSZk3sfaf5I1TKUnmJGeydmOf5F1mzJZ4KAgAA
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Vincent Jardin <vjardin@free.fr>, Donald Hunter <donald.hunter@gmail.com>, 
 Nicolas Dichtel <nicolas.dichtel@6wind.com>, 
 Simon Horman <horms@kernel.org>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, Shuah Khan <shuah@kernel.org>
Cc: linux-kernel@vger.kernel.org, netdev@vger.kernel.org, 
 linux-doc@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 =?utf-8?q?Asbj=C3=B8rn_Sloth_T=C3=B8nnesen?= <ast@fiberby.net>, 
 Danielle Ratson <danieller@nvidia.com>, 
 Stephen Hemminger <stephen@networkplumber.org>, 
 Willem de Bruijn <willemb@google.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797806519; l=11425;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=e6HF8Cjy7owNdMKPwVObfT4oKPCD0Ojf7lGyD2Rhtgc=;
 b=45OlLmi3hZ0egd01zYWX9ky9ndXXsKyHdL3HmWVuCacXEaVPbFgE65FqIcZHuBHQAjFRPCAT0
 Px3QC5osMvuBxM1mQBNZmvuDSMbRBDj+17qkCQIuKjFau6eKNRWn3IK
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

LISP (Locator/ID Separation Protocol, RFC 9300) carries the packets sent
to an endpoint identifier (EID) over UDP, to a routing locator (RLOC) of
the site of that EID. An EID prefix and its RLOCs are a mapping, which
the LISP control plane (RFC 9301) provides.

This series adds the data plane of a LISP router (xTR): a tunnel device,
link kind "lisp", for IPv4 and IPv6 EIDs over IPv4 and IPv6 RLOCs.

A mapping is a route. The device takes the RLOC of a packet from its
tunnel metadata, which the lwtunnel encapsulation of the route
or of its nexthop provides. A remote site is a nexthop, shared by its
EID prefixes:

  ip link add link wan name lisp101 type lisp id 101 local 192.0.2.1
  ip link set lisp101 master site up
  ip -6 nexthop add id 1 encap ip dst 198.51.100.1 dev lisp101
  ip route add 10.2.0.0/24 vrf site nhid 1
  ip -6 route add 2001:db8:2::/48 vrf site nhid 1

Design:

- The kernel has no map-cache and it does not resolve anything: no
  upcall, no state that the packets of a host create. Its tables are the
  routes and the nexthops, which a control plane in user space writes,
  as it does for any other routing protocol. A packet without RLOC ends
  up dropped.

- A remote site is a nexthop object, not a device: it has been designed
  to scale.

- The common UDP tunnel code is used: its sockets, GRO cells, GSO, the
  dst cache of the encapsulation, and a zero UDP checksum unless the
  encapsulation asks for one.

Note: a LISP driver was posted to netdev back to 2014 and was not
merged. It had a device per remote RLOC and IPv4 RLOCs only, and a
map-cache that traffic fills was not accepted.
lwtunnels is an alternative.

This design shall allow routing daemons like FRRouting to support LISP.

Interoperability:
I ran 2 interoperability tests: first with lispers.net as an xTR, and
then, at Stephen's request, with an evaluation image of a Cisco CSR1000v
as another xTR.
For the Cisco tests, I used static mappings with Cisco
CLI and with iproute2 lisp extension.
I have also started running the same tests with the WIP FRR lispd.
In all cases tested so far, the kernel LISP implementation interoperates
correctly with the Cisco xTR.

Patches:
- patch 1 adds the driver, drivers/net/lisp.c, and its link attributes
- patch 2 describes them in the rt-link netlink spec
- patch 3 adds Documentation/networking/lisp.rst
- patch 4 adds a selftest, lisp.sh
- patch 5 adds a scale selftest, lisp_scale.sh

The series only adds: no existing code path is changed.

The lisp support of iproute2 is a separate series, for
iproute2-next. The tests are skipped without it:

  https://lore.kernel.org/all/20261208-iproute2-lisp-v2-0-2351d992fa39@free.fr/

PS: It is posted as RFC because net-next is closed. I will repost
when it reopens.

---
Changes in v7:
- 1/5: follow vxlan and geneve: lisp_open() does not waits for a grace
  period after lisp_stop(): it means that a packet received during a
  down or an up is handled as if it came just before or just
  after it. (Jakub Kicinski)
- 1/5: the comment of lisp_dst_cache() no longer tells that every
  encapsulation has a dst cache (Sashiko)
- 3/5: the headers that are sent and accepted
- 3/5: packet not longer than the minimum PMTU is encapsulated in
  an outer packet that may be fragmented (Sashiko)
- 4/5, 5/5: skip tests of a group of nexthops without IPv4
  multipath routes (Sashiko)
- 5/5: helper to the packet counters of the device (Sashiko)
- Interoperability notes with Cisco and lispers.net, cover
  letter (Stephen Hemminger)
- Both Sashiko's reviews of v6:
  https://sashiko.dev/#/patchset/20261216-for-upstream-lisp-v1-v6-0-93df2392ef17%40free.fr
  https://netdev-ai.bots.linux.dev/sashiko/#/patchset/20261216-for-upstream-lisp-v1-v6-0-93df2392ef17%40free.fr
- Link to v6: https://lore.kernel.org/r/20261216-for-upstream-lisp-v1-v6-0-93df2392ef17@free.fr

Changes in v6:
- 1/5: lisp_open() no longer uses the iterator of its loop on the
  sockets after that loop (Matthieu Baerts, coccicheck)
- 1/5: lisp_open() waits for the grace period since lisp_stop() even
  when the l3mdev of the device did not change (Sashiko)
- 1/5: only the LISP device of a route uses the dst cache of its
  encapsulation, and not with the metadata of tc or BPF: the lookup that
  fills it depends on the link, the local RLOC and the netns of the
  device (Sashiko on v4)
- 3/5: the sender of a packet too big for the path is told the size to
  send, not the size that fits (Sashiko)
- 3/5: every packet too big for the path is counted as a transmit error,
  whether its sender is told the size or not (Sashiko on v4)
- 3/5: after its link moves to another VRF, the device sends in the new
  one at once, and the down and up that reception needs removes its
  nexthops and routes (Sashiko on v4)
- 4/5: test of the packets that tc redirects to another LISP device
- 4/5: the test of a stack of devices checks that a device was stacked
  on another one, and waits for the whole stack to go (Sashiko)
- 4/5: no VRF, IPv6 or tc piece of the test in the kernel is a skip, as
  in 5/5
- 5/5: no VRF, IPv6, clsact, flower or gact in the kernel is a skip
  (Sashiko)
- Sashiko's review of v4, on the list:
  https://lore.kernel.org/r/179729933807.3136.1532167951769598731@kernel.org
- Sashiko's review of v5:
  https://sashiko.dev/#/patchset/20261213-for-upstream-lisp-v1-v5-0-901b187a1d18%40free.fr
- Link to v5: https://lore.kernel.org/r/20261213-for-upstream-lisp-v1-v5-0-901b187a1d18@free.fr

Changes in v5, mainly Sashiko's comments, some my own tests:
- 1/5: 1 table of instance IDs per netns: the table of a socket was
  freed while the receive path could still read it (Sashiko)
- 1/5: LISP device is stacked on its link, unless that one is a VRF,
  so that the kernel bounds the nesting (Sashiko)
- 1/5: the NETDEV_UNREGISTER sent again for an unregistered link is
  ignored (Sashiko)
- 1/5: the sockets take the UDP GSO packets, not the fraglists, whose
  next packets missed the outer DSCP, ECN and TTL (Sashiko)
- 1/5: the IPv4 floor of the path MTU is net.ipv4.route.min_pmtu:
  up to it, a packet goes in an outer packet that may be fragmented
- 2/5: lisp entries are before the ovpn ones, a series that appends
  its own does not conflict
- 4/5: test the stacking and the min_pmtu path
- 4/5: TCP test files are in their own directory, nstat and tc are
  required, no namespaces is a skip (Sashiko)
- 5/5: churn_test() checks its batches and ends its loops, down_test()
  waits for a packet, tc is required, no namespaces is a skip (Sashiko)
- Sashiko's review of v4:
  https://sashiko.dev/#/patchset/20261211-for-upstream-lisp-v1-v4-0-41c75021efae%40free.fr
- Link to v4: https://lore.kernel.org/r/20261211-for-upstream-lisp-v1-v4-0-41c75021efae@free.fr

Changes in v4:
- 1/5: a packet with the metadata of tc or of BPF gets no ICMP error:
  icmp_ndo_send() needs a route (Willem de Bruijn)
- 1/5: skb_copy_bits() reads the version of the inner header, a LISP
  header without payload is counted (Paolo Abeni)
- 1/5: lisp_newlink() checks the other devices and links the new one
  with one lock, before register_netdevice(): after it, udev would see
  a device that is then refused (Paolo Abeni)
- 1/5: rhashtable of the instance IDs of a socket (Paolo Abeni)
- 1/5: a local IPv4 RLOC cannot be a loopback nor a link-local address,
  as an IPv6 one (Sashiko)
- 1/5: for the instance IDs that are taken, the VRF of a device that is
  up is the one that it was set up with (Sashiko)
- 2/5, 3/5: document these rules
- 4/5: test them; a device that is created by mistake does not fail the
  next checks (Sashiko)
- 5/5: setup() installs the sites, a test runs without the others
  (Sashiko)
- 5/5: run time on the CI of netdev (Paolo Abeni)
- rebase on net-next, link to the v2 of the iproute2 series
- Sashiko's review of v3:
  https://netdev-ai.bots.linux.dev/sashiko/#/patchset/20261202-for-upstream-lisp-v1-v3-0-5106ead913fd%40free.fr
- Link to v3: https://lore.kernel.org/r/20261202-for-upstream-lisp-v1-v3-0-5106ead913fd@free.fr

Some of the following are based on
  https://netdev-ai.bots.linux.dev/sashiko/#/patchset/20261128-for-upstream-lisp-v1-v2-0-68e8649c3ed2%40free.fr
reviews.

Changes in v3:
- 1/5: a local IPv6 RLOC is refused when IPv6 is not enabled
- 2/5: checks of id and of local6, either id or collect-metadata
- 3/5: the VRF of the RLOCs is read when the device is set up
- 3/5: udp_l3mdev_accept with the RLOCs in the main table
- 3/5: the remote RLOC of the examples is not the local one, only the
  IPv4 routes are compared with each other
- 3/5: rp_filter of a device without IPv4 address: 2 is the same check,
  "all" is left as it is (Sashiko)
- 3/5: the checks of the sources do not see the instance ID of a device
  that collects metadata (Sashiko)
- 3/5: the device that collects metadata sends with the id of the
  encapsulation, the RLOC of a packet is not authenticated (Sashiko)
- 4/5: the change of a local RLOC is refused by the kernel, not by ip
- 4/5: flush the path MTU of x1 in the VRF of its RLOCs (Sashiko)
- 5/5: withdraw_test() checks IPv4 and IPv6 apart (Sashiko)
- Cc Willem de Bruijn
- Link to v2: https://lore.kernel.org/r/20261128-for-upstream-lisp-v1-v2-0-68e8649c3ed2@free.fr

Changes in v2, based on CI's checks:
- 1/5: fix to 80 columns
- 4/5, 5/5: fix shellcheck report
- 4/5, 5/5: wrap the lines to 80 columns
- Cc recent contributors of rt-link.yaml

Changes in v2, based on Sashiko's review:
- 1/5: link an instance device again only after an RCU grace period
  since it left its chain (lisp_stop(), lisp_open())
- 1/5: fix build without CONFIG_IPV6
- 3/5: device with an instance ID that is down leaves its packets to
  the device that collects metadata
- 3/5: rp_filter is the larger of the value of "all" and of the device,
  ip6tables rpfilter or the nftables fib expression for IPv6
- 4/5: flush the path MTU of the host on each pass of mtu_test()
- 5/5: churn_test() improvements
- Link to v1: https://lore.kernel.org/r/20261126-for-upstream-lisp-v1-v1-0-7382a4bcfd9b@free.fr

---
Vincent Jardin (5):
      lisp: add LISP (Locator/ID Separation Protocol)
      netlink: specs: rt-link: add the lisp link type
      docs: net: document the LISP devices
      selftests: net: add a test of the LISP devices
      selftests: net: add a scale test for LISP

 Documentation/netlink/specs/rt-link.yaml  |   43 +
 Documentation/networking/index.rst        |    1 +
 Documentation/networking/lisp.rst         |  213 +++++
 MAINTAINERS                               |    8 +
 drivers/net/Kconfig                       |   20 +
 drivers/net/Makefile                      |    1 +
 drivers/net/lisp.c                        | 1139 ++++++++++++++++++++++++
 include/uapi/linux/if_link.h              |   12 +
 tools/testing/selftests/net/Makefile      |    2 +
 tools/testing/selftests/net/config        |    4 +
 tools/testing/selftests/net/lisp.sh       | 1347 +++++++++++++++++++++++++++++
 tools/testing/selftests/net/lisp_scale.sh |  591 +++++++++++++
 12 files changed, 3381 insertions(+)
---
base-commit: 5d3c93171e62a9892679b0c19d591533521a24bc
change-id: 20261126-for-upstream-lisp-v1-b47ac698d026

Best regards,
-- 
Vincent Jardin <vjardin@free.fr>

