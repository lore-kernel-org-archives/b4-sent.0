From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.12.y 0/5] Five networking security fixes for 6.12.y
Date: Fri, 11 Dec 2026 05:46:03 +0000
Message-Id: <20261211-net-612-v1-0-e8e468317c58@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAByOG2sC/y2MWwrCMBQFt1Lut7c2EVp1K+JHHqc2IqnkRlFK9
 26i/p0zDLOQIAUIHZuFEp5BwhzLUZuG3GTiBRx8+aQ73SutFEdkLov9aA971w3AbqBi3xPG8Pq
 WTtS3SrdvOv+4POwVLtdMNa0RsE0muqkiQfR5nm9c+fafp3X9AP+kzsmbAAAA
X-Change-ID: 20261211-net-612-dfb98c07ee37
To: stable@vger.kernel.org
Cc: Alice Mikityanska <alice@isovalent.com>, 
 Andrea Mayer <andrea.mayer@uniroma2.it>, 
 Nikolay Aleksandrov <razor@blackwall.org>, Roopa Prabhu <roopa@nvidia.com>, 
 Pablo Neira Ayuso <pablo@netfilter.org>, 
 Jozsef Kadlecsik <kadlec@netfilter.org>, Eric Dumazet <edumazet@google.com>, 
 Jakub Kicinski <kuba@kernel.org>, netdev@vger.kernel.org, 
 bridge@lists.linux.dev, netfilter-devel@vger.kernel.org, 
 coreteam@netfilter.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796967964; l=1850;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=jpViX6ESqsGAo6uykrIo86YDIOJ0yrqiUuC92U+ENxI=;
 b=hzVKLIhBBUwEbAphmXMmZaOSG9OLvjjvR9Fb9cmvYZfS5JquC30mRhBBP62FiLrH9/R57yOVh
 m34Ub38uUJtAxF4J0CpFagqw2fUsO9SurdQJMqhzSIzhjkC9Kdd8bSs
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Five fixes that 6.18.y already has, all clean cherry-picks. Each
patch lists the tests that ran on v6.12.121.

1. net: ipv4: Fix UDP length overflow with PMTU discover and big MTU
   (CVE-2026-98393)
2. seg6: ensure packet data is writable before modifying SRH and IPv6
   DA (CVE-2026-98802). This one is larger than usual for stable, about
   140 changed lines, because it covers every SRH write path.
3. net: bridge: vlan: fix bugs caused by switchdev deletion errors
   (CVE-2026-98285)
4. netfilter: nf_nat: unregister and release hooks on error
   (CVE-2026-98321)
5. netlink: do not free nlk->groups while lockless readers can use it
   (CVE-2026-98284)

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Alice Mikityanska (1):
      net: ipv4: Fix UDP length overflow with PMTU discover and big MTU

Andrea Mayer (1):
      seg6: ensure packet data is writable before modifying SRH and IPv6 DA

Eric Dumazet (1):
      netlink: do not free nlk->groups while lockless readers can use it

Nikolay Aleksandrov (1):
      net: bridge: vlan: fix bugs caused by switchdev deletion errors

Pablo Neira Ayuso (1):
      netfilter: nf_nat: unregister and release hooks on error

 net/bridge/br_vlan.c        |  31 +++++-----
 net/ipv4/ip_output.c        |   1 +
 net/ipv6/seg6_local.c       | 140 ++++++++++++++++++++++++++++++++++++--------
 net/netfilter/nf_nat_core.c |  46 ++++++++++-----
 net/netlink/af_netlink.c    |  42 ++++++++++---
 net/netlink/diag.c          |  20 +++++--
 6 files changed, 212 insertions(+), 68 deletions(-)
---
base-commit: 9d1a0a88d90ae4f45ec1a123b0a20ffd35ae54e4
change-id: 20261211-net-612-dfb98c07ee37

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

