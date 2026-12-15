From: sppmaster <sppmaster@proton.me>
Subject: [PATCH nft v2 0/2] cache: filter set element fetching to target
 sets
Date: Wed, 16 Dec 2026 01:17:24 +0200
Message-Id: <20261216-b4-setelem-cache-filter-v2-0-d63d6f9238ef@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQ6CMBREr0L+2m9oRQFX3sOwgHYqNUBJW4mGc
 HcBD+ByJm/ezBTgLQJdk5k8JhusG9YgDwmpth4eYKvXTDKVFyGF4CbjgIgOPatatWBjuwjP51y
 LQmuNsgSt69HD2PduvtNgIlW/MryaJ1TcnBvW2hCd/+z/k9jhv1eT4JRVak5NVuaFhLiN3kU3H
 HtQtSzLF2XObwfVAAAA
X-Change-ID: 20261211-b4-setelem-cache-filter-57d18ddde99e
To: netfilter-devel@vger.kernel.org
Cc: Pablo Neira Ayuso <pablo@netfilter.org>, 
 Florian Westphal <fw@strlen.de>, Phil Sutter <phil@nwl.cc>, 
 Thomas Coward <thomas01155@gmail.com>, sppmaster <sppmaster@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797376679; l=2700;
 i=sppmaster@proton.me; s=20261211; h=from:subject:message-id;
 bh=1Q1yVnRSo/kr9tWcL+hHT7A+q7Rn80fRsGMuauFTVWI=;
 b=u8Qi+HQlijs/To5KxaXKUn5B52H1CG1YpbdATx0DbENcDWIyQ4EVZRaDgtENkOKEFtOdd5/Xq
 hhKQtADySNUCnBMH4TY+Ip433lUEY5zAuux93d3bsrUgW+/E9B58pbA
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
  nft-f/, and json/ tests pass (including the updated
  cache/0012_setelem_filter_0 test)
- tests/py: sets tests pass
- tests/json_echo: pass

[1] https://bugzilla.netfilter.org/show_bug.cgi?id=1735

---
Changes in v2:
- Also collect non-concat interval sets with initial elements from
  add/create set/map and table declarations in setelem_filter_add(), so
  mixed batches (such as `add set` with auto-merge or interval overlap
  checks combined with `add element` on another set) fetch the declared
  set when another command requests the element cache. Thanks to Thomas
  Coward for testing v1 on OpenWrt and reporting the mixed-batch
  regression.
- Extend tests/shell/testcases/cache/0012_setelem_filter_0 (and dumps)
  with mixed add-set + add-element cases covering both auto-merge and
  non-auto-merge interval overlap checks.
- Link to v1: https://patch.msgid.link/20261211-b4-setelem-cache-filter-v1-0-c0f3b49782e1@proton.me

---
sppmaster (2):
      cache: filter set element fetching to target sets
      tests: shell: verify set element cache filtering

 include/cache.h                                    |   8 +
 src/cache.c                                        | 187 ++++++++++++++++++--
 tests/shell/testcases/cache/0012_setelem_filter_0  | 152 ++++++++++++++++
 .../cache/dumps/0012_setelem_filter_0.json-nft     | 195 +++++++++++++++++++++
 .../cache/dumps/0012_setelem_filter_0.nft          |  61 +++++++
 5 files changed, 590 insertions(+), 13 deletions(-)
---
base-commit: 1e1bb3449af0f256eb006d5de242bb1f64632d68
change-id: 20261211-b4-setelem-cache-filter-57d18ddde99e

Best regards,
--  
sppmaster <sppmaster@proton.me>

