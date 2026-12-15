From: sppmaster <sppmaster@proton.me>
Date: Wed, 16 Dec 2026 01:17:26 +0200
Subject: [PATCH nft v2 2/2] tests: shell: verify set element cache
 filtering
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-b4-setelem-cache-filter-v2-2-d63d6f9238ef@proton.me>
References: <20261216-b4-setelem-cache-filter-v2-0-d63d6f9238ef@proton.me>
In-Reply-To: <20261216-b4-setelem-cache-filter-v2-0-d63d6f9238ef@proton.me>
To: netfilter-devel@vger.kernel.org
Cc: Pablo Neira Ayuso <pablo@netfilter.org>, 
 Florian Westphal <fw@strlen.de>, Phil Sutter <phil@nwl.cc>, 
 Thomas Coward <thomas01155@gmail.com>, sppmaster <sppmaster@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797376679; l=11417;
 i=sppmaster@proton.me; s=20261211; h=from:subject:message-id;
 bh=O7+yMNvd4UOitGjeyce5VL7vUmJODy5wGVvuAD3LdCw=;
 b=QNUdZlvrHvX1/FIEYdBTZPeoliZEwd7eq2kk6B4tsVisAzvhjbhSb8I78KjIfuczM6v8e2+gh
 skWs0//S6syCd7vNfCSVYOR01ZeHdp+g5bTdx6iFWt8cb+e2cXTwp6V
X-Developer-Key: i=sppmaster@proton.me; a=ed25519;
 pk=XVJ1Y0g274AUzpivO9JvYwMyZIK+PqrOOJQMZguIdn0=
X-Endpoint-Received: by B4 Relay for sppmaster@proton.me/20261211 with auth_id=1838
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a cache test using --debug=netlink to verify that set element
operations (single add on interval and non-interval sets, multi-set
element batches, flush+add batches, table declarations with auto-merge
sets, mixed add-set + add-element batches for both auto-merge and
interval overlap checking, and persistent interactive contexts) only
fetch elements for the required target set(s) and skip unrelated
interval sets.

Closes: https://bugzilla.netfilter.org/show_bug.cgi?id=1735
Signed-off-by: sppmaster <sppmaster@proton.me>
---
 tests/shell/testcases/cache/0012_setelem_filter_0  | 152 ++++++++++++++++
 .../cache/dumps/0012_setelem_filter_0.json-nft     | 195 +++++++++++++++++++++
 .../cache/dumps/0012_setelem_filter_0.nft          |  61 +++++++
 3 files changed, 408 insertions(+)

diff --git a/tests/shell/testcases/cache/0012_setelem_filter_0 b/tests/shell/testcases/cache/0012_setelem_filter_0
new file mode 100755
index 0000000..baebda7
--- /dev/null
+++ b/tests/shell/testcases/cache/0012_setelem_filter_0
@@ -0,0 +1,152 @@
+#!/bin/bash
+
+set -e
+
+fail() {
+	echo "$*"
+	exit 1
+}
+
+$NFT -f - <<EOF
+table inet t_other {
+	set s_big {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 10.1.0.0/24, 10.2.0.0/24 }
+	}
+}
+table inet t_work {
+	set s_ival1 {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 198.51.100.1 }
+	}
+	set s_ival2 {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 198.51.100.2 }
+	}
+	set s_unrelated {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 192.0.2.99 }
+	}
+	set s_hash {
+		type ipv4_addr
+		elements = { 203.0.113.1 }
+	}
+}
+EOF
+
+# 1. Single add element on interval set: fetch ONLY s_ival1, never s_unrelated or t_other
+out=$($NFT --debug=netlink add element inet t_work s_ival1 '{ 198.51.100.10 }' 2>&1)
+echo "$out" | grep -q 'c6336401' || fail "missing target set element in cache"
+echo "$out" | grep -qE '0a010000|0a020000|c0000263' && fail "fetched unrelated interval set on single add"
+
+# 2. Single add element on non-interval hash set: fetch ZERO existing elements
+out=$($NFT --debug=netlink add element inet t_work s_hash '{ 203.0.113.2 }' 2>&1)
+echo "$out" | grep -qE '0a010000|0a020000|c0000263|c6336401|cb007101' && fail "fetched elements for non-interval hash set"
+
+# 3. Multi-set element batch in one table: fetch ONLY s_ival1 & s_ival2, never s_unrelated or t_other
+out=$($NFT --debug=netlink -f - <<EOF 2>&1
+add element inet t_work s_ival1 { 198.51.100.11 }
+add element inet t_work s_ival2 { 198.51.100.20 }
+EOF
+)
+echo "$out" | grep -q 'c6336401' || fail "missing s_ival1 in multi-set batch"
+echo "$out" | grep -q 'c6336402' || fail "missing s_ival2 in multi-set batch"
+echo "$out" | grep -qE '0a010000|0a020000|c0000263' && fail "fetched unrelated interval set in multi-set batch"
+
+# 4. flush set + add element in same batch: fetch ZERO elements
+out=$($NFT --debug=netlink -f - <<EOF 2>&1
+flush set inet t_work s_ival1
+add element inet t_work s_ival1 { 198.51.100.55 }
+EOF
+)
+echo "$out" | grep -qE '0a010000|0a020000|c0000263|c6336401' && fail "fetched elements on flush+add batch"
+
+# 5. Table block adding a new auto-merge set: must not dump t_other or unrelated sets
+out=$($NFT --debug=netlink -f - <<EOF 2>&1
+table inet t_work {
+	set s_new {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 198.51.100.100 }
+	}
+}
+EOF
+)
+echo "$out" | grep -qE '0a010000|0a020000|c0000263' && fail "fetched unrelated sets on table auto-merge add"
+
+# 6. Persistent context (-i): get -> add -> get must refresh cleanly across sets
+out=$($NFT -i <<EOF
+get element inet t_work s_ival1 { 198.51.100.55 }
+add element inet t_work s_ival2 { 198.51.100.21 }
+get element inet t_work s_ival2 { 198.51.100.21 }
+EOF
+)
+echo "$out" | grep -q '198.51.100.20/31' || fail "persistent context auto-merge failed"
+
+# 7. Mixed batch: add set (auto-merge with initial elements) + add element on another set:
+#    must fetch target auto-merge set 'a' without dumping s_big or s_unrelated
+$NFT -f - <<EOF
+table inet t_mixed {
+	set a {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 192.0.2.0/25 }
+	}
+	set b {
+		type ipv4_addr
+	}
+}
+EOF
+out=$($NFT --debug=netlink -f - <<EOF 2>&1
+add set inet t_mixed a {
+	type ipv4_addr
+	flags interval
+	auto-merge
+	elements = { 192.0.2.0/24 }
+}
+add element inet t_mixed b { 198.51.100.1 }
+EOF
+)
+echo "$out" | grep -q 'c0000200' || fail "missing auto-merge set a in mixed batch cache"
+echo "$out" | grep -qE '0a010000|0a020000|c0000263' && fail "fetched unrelated interval set in mixed add-set batch"
+$NFT list set inet t_mixed a | grep -q '192.0.2.0/24' || fail "mixed batch auto-merge did not grow set a to /24"
+$NFT list set inet t_mixed b | grep -q '198.51.100.1' || fail "mixed batch did not add element to set b"
+
+# 8. Mixed batch: non-auto-merge interval set with overlapping elements + add element:
+#    must fetch 'c' for userspace overlap check without dumping s_big or s_unrelated
+$NFT -f - <<EOF
+table inet t_mixed {
+	set c {
+		type ipv4_addr
+		flags interval
+		elements = { 192.0.2.0/25 }
+	}
+}
+EOF
+set +e
+out=$($NFT --debug=netlink -f - <<EOF 2>&1
+add set inet t_mixed c {
+	type ipv4_addr
+	flags interval
+	elements = { 192.0.2.0/24 }
+}
+add element inet t_mixed b { 198.51.100.2 }
+EOF
+)
+rc=$?
+set -e
+[ "$rc" -ne 0 ] || fail "overlapping non-auto-merge set in mixed batch unexpectedly succeeded"
+echo "$out" | grep -q 'interval overlaps with an existing one' || fail "missing userspace overlap error in mixed batch"
+echo "$out" | grep -qE '0a010000|0a020000|c0000263' && fail "fetched unrelated interval set in mixed overlap batch"
+
+exit 0
diff --git a/tests/shell/testcases/cache/dumps/0012_setelem_filter_0.json-nft b/tests/shell/testcases/cache/dumps/0012_setelem_filter_0.json-nft
new file mode 100644
index 0000000..11e1148
--- /dev/null
+++ b/tests/shell/testcases/cache/dumps/0012_setelem_filter_0.json-nft
@@ -0,0 +1,195 @@
+{
+  "nftables": [
+    {
+      "metainfo": {
+        "version": "VERSION",
+        "release_name": "RELEASE_NAME",
+        "json_schema_version": 1
+      }
+    },
+    {
+      "table": {
+        "family": "inet",
+        "name": "t_other",
+        "handle": 0
+      }
+    },
+    {
+      "set": {
+        "family": "inet",
+        "name": "s_big",
+        "table": "t_other",
+        "type": "ipv4_addr",
+        "handle": 0,
+        "flags": [
+          "interval"
+        ],
+        "auto-merge": true,
+        "elem": [
+          {
+            "prefix": {
+              "addr": "10.1.0.0",
+              "len": 24
+            }
+          },
+          {
+            "prefix": {
+              "addr": "10.2.0.0",
+              "len": 24
+            }
+          }
+        ]
+      }
+    },
+    {
+      "table": {
+        "family": "inet",
+        "name": "t_work",
+        "handle": 0
+      }
+    },
+    {
+      "set": {
+        "family": "inet",
+        "name": "s_ival1",
+        "table": "t_work",
+        "type": "ipv4_addr",
+        "handle": 0,
+        "flags": [
+          "interval"
+        ],
+        "auto-merge": true,
+        "elem": [
+          "198.51.100.55"
+        ]
+      }
+    },
+    {
+      "set": {
+        "family": "inet",
+        "name": "s_ival2",
+        "table": "t_work",
+        "type": "ipv4_addr",
+        "handle": 0,
+        "flags": [
+          "interval"
+        ],
+        "auto-merge": true,
+        "elem": [
+          "198.51.100.2",
+          {
+            "prefix": {
+              "addr": "198.51.100.20",
+              "len": 31
+            }
+          }
+        ]
+      }
+    },
+    {
+      "set": {
+        "family": "inet",
+        "name": "s_unrelated",
+        "table": "t_work",
+        "type": "ipv4_addr",
+        "handle": 0,
+        "flags": [
+          "interval"
+        ],
+        "auto-merge": true,
+        "elem": [
+          "192.0.2.99"
+        ]
+      }
+    },
+    {
+      "set": {
+        "family": "inet",
+        "name": "s_hash",
+        "table": "t_work",
+        "type": "ipv4_addr",
+        "handle": 0,
+        "elem": [
+          "203.0.113.1",
+          "203.0.113.2"
+        ]
+      }
+    },
+    {
+      "set": {
+        "family": "inet",
+        "name": "s_new",
+        "table": "t_work",
+        "type": "ipv4_addr",
+        "handle": 0,
+        "flags": [
+          "interval"
+        ],
+        "auto-merge": true,
+        "elem": [
+          "198.51.100.100"
+        ]
+      }
+    },
+    {
+      "table": {
+        "family": "inet",
+        "name": "t_mixed",
+        "handle": 0
+      }
+    },
+    {
+      "set": {
+        "family": "inet",
+        "name": "a",
+        "table": "t_mixed",
+        "type": "ipv4_addr",
+        "handle": 0,
+        "flags": [
+          "interval"
+        ],
+        "auto-merge": true,
+        "elem": [
+          {
+            "prefix": {
+              "addr": "192.0.2.0",
+              "len": 24
+            }
+          }
+        ]
+      }
+    },
+    {
+      "set": {
+        "family": "inet",
+        "name": "b",
+        "table": "t_mixed",
+        "type": "ipv4_addr",
+        "handle": 0,
+        "elem": [
+          "198.51.100.1"
+        ]
+      }
+    },
+    {
+      "set": {
+        "family": "inet",
+        "name": "c",
+        "table": "t_mixed",
+        "type": "ipv4_addr",
+        "handle": 0,
+        "flags": [
+          "interval"
+        ],
+        "elem": [
+          {
+            "prefix": {
+              "addr": "192.0.2.0",
+              "len": 25
+            }
+          }
+        ]
+      }
+    }
+  ]
+}
diff --git a/tests/shell/testcases/cache/dumps/0012_setelem_filter_0.nft b/tests/shell/testcases/cache/dumps/0012_setelem_filter_0.nft
new file mode 100644
index 0000000..3fc47b9
--- /dev/null
+++ b/tests/shell/testcases/cache/dumps/0012_setelem_filter_0.nft
@@ -0,0 +1,61 @@
+table inet t_other {
+	set s_big {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 10.1.0.0/24, 10.2.0.0/24 }
+	}
+}
+table inet t_work {
+	set s_ival1 {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 198.51.100.55 }
+	}
+
+	set s_ival2 {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 198.51.100.2, 198.51.100.20/31 }
+	}
+
+	set s_unrelated {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 192.0.2.99 }
+	}
+
+	set s_hash {
+		type ipv4_addr
+		elements = { 203.0.113.1, 203.0.113.2 }
+	}
+
+	set s_new {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 198.51.100.100 }
+	}
+}
+table inet t_mixed {
+	set a {
+		type ipv4_addr
+		flags interval
+		auto-merge
+		elements = { 192.0.2.0/24 }
+	}
+
+	set b {
+		type ipv4_addr
+		elements = { 198.51.100.1 }
+	}
+
+	set c {
+		type ipv4_addr
+		flags interval
+		elements = { 192.0.2.0/25 }
+	}
+}

-- 
2.53.0

