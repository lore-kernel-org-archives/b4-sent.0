From: sppmaster <sppmaster@proton.me>
Subject: [PATCH nft 0/2] cache: filter set element fetching to target sets
Date: Fri, 11 Dec 2026 15:08:58 +0200
Message-Id: <20261211-b4-setelem-cache-filter-v1-0-c0f3b49782e1@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMwQrCMBAFf6Xs2QUTrFp/RTy02Re7UqNkoxRK/
 92oxxmYWciQFUanZqGMt5o+UgW3aSiMfbqCVSqT3/q9887xsGNDwYQ7hz6M4KhTQeb2IO4oIug
 6UK2fGVHn3/lMKRa6/KW9hhtC+T5pXT/sUvnZgAAAAA==
X-Change-ID: 20261211-b4-setelem-cache-filter-57d18ddde99e
To: netfilter-devel@vger.kernel.org
Cc: Phil Sutter <phil@nwl.cc>, Pablo Neira Ayuso <pablo@netfilter.org>, 
 Florian Westphal <fw@strlen.de>, sppmaster <sppmaster@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796994547; l=1973;
 i=sppmaster@proton.me; s=20261211; h=from:subject:message-id;
 bh=yyGxFOqaHQpVTMOFB9d8wHCz5T4n2uSxQDNoGp/2rp4=;
 b=uX46F3gHZNeDs1RaX3U698ax87kWi/M/Bmf1tMqY78tIOiPaIDd4ByyvwL0dD7JoPd4i6Sd4m
 D24YlejycnkAFDsngtMLyzFxPSn/BOvtUoeZi2QOjKcNCwOpfJOVg3o
X-Developer-Key: i=sppmaster@proton.me; a=ed25519;
 pk=XVJ1Y0g274AUzpivO9JvYwMyZIK+PqrOOJQMZguIdn0=
X-Endpoint-Received: by B4 Relay for sppmaster@proton.me/20261211 with auth_id=1838
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series addresses Netfilter Bugzilla #1735 [1], where set element
operations (and table declarations containing auto-merge interval sets)
cause libnftables to dump every non-concat interval set across all tables
in the kernel on each update.

In setups combining large blocklist interval sets (e.g. ~65k-240k elements
in a separate table) with frequent single-IP or batched element updates
(e.g. dnsmasq nftset or policy-based routing), every element insertion
dumped, parsed, and freed the entire blocklist table from netlink.

On an aarch64_cortex-a53 router with ~65k interval elements in an unrelated
table, a single `nft add element` into a ~270-element interval set drops
from 12,621 mmap / 116 recvmsg (448 ms syscall time) to 71 mmap / 10 recvmsg
(2.85 ms syscall time, ~157x faster), and a multi-set element batch drops
to 30 mmap / 12 recvmsg.

Tested against the upstream nftables test suites on Linux 7.2:
- tests/shell: all cache/, sets/, maps/, transactions/, listing/, nft-i/,
  nft-f/, json/, and optimizations/ tests pass (including the new
  cache/0012_setelem_filter_0 test)
- tests/py: all sets/maps/vmaps tests pass
- tests/json_echo: pass

[1] https://bugzilla.netfilter.org/show_bug.cgi?id=1735

---
sppmaster (2):
      cache: filter set element fetching to target sets
      tests: shell: verify set element cache filtering

 include/cache.h                                    |   8 ++
 src/cache.c                                        | 148 +++++++++++++++++++--
 tests/shell/testcases/cache/0012_setelem_filter_0  |  95 +++++++++++++
 .../cache/dumps/0012_setelem_filter_0.json-nft     | 135 +++++++++++++++++++
 .../cache/dumps/0012_setelem_filter_0.nft          |  42 ++++++
 5 files changed, 415 insertions(+), 13 deletions(-)
---
base-commit: 1e1bb3449af0f256eb006d5de242bb1f64632d68
change-id: 20261211-b4-setelem-cache-filter-57d18ddde99e

Best regards,
--  
sppmaster <sppmaster@proton.me>

