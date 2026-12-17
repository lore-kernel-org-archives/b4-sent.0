MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-gro-tc-meta-v3-1-de274b6c1a26@certik.com>
X-B4-Tracking: v=1; b=H4sIADZ0I2sC/yWMQQ7CIBBFr9LM2kkoGrBexXQBdNpidDAMGpOmd
 xd0+V7+fxsI5UgCl26DTO8oMXGF46GDsDpeCONUGbTSpte9xSUnLAEfVBwO1phZDSd7JgX18cw
 0x8+vdgWmAuNfysvfKJTWaTPvhNBnx2FtSoinktIdm4d9/wKxnxaElAAAAA==
X-Change-ID: 20261217-gro-tc-meta-9766f09478e0
From: Dickson Wu <dickson.wu@certik.com>
Date: Thu, 17 Dec 2026 05:54:11 +0000
Subject: [PATCH net v3] net: gro: preserve TC CT and MRU metadata
To: netdev@vger.kernel.org
Cc: davem@davemloft.net, edumazet@kernel.org, kuba@kernel.org, 
 pabeni@redhat.com, willemb@google.com, horms@kernel.org, jhs@mojatatu.com, 
 jiri@resnulli.us
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797485622; l=13810;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=1SHq0IPNRGEvj6OlPpMVEPLoooTS58sqNjOZV4TrN2Y=;
 b=gd1MDTID41IsgqUiA0GKImlqsxe2aZxDhHyy79UvjekaDZ/AcVv142g4hRzmoILzZ53lbumkK
 S4t47i22o7/BYpc2zR0TAai2CZxwUQ0WjQ3znZbQK8gJ3qMc3/dmZMg
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

GRO and traffic control share skb->cb. The change that added
qdisc_skb_cb.pkt_segs placed tc_skb_cb.mru at bytes 38-39, where GRO
stores inner_network_offset. It also moved the post_ct bits into byte
30, where GRO stores flow and checksum flags. The CT bits already
overlapped GRO state before that change; MRU also overlapped GRO's
checksum at bytes 34-35 on the older layout.

An encapsulated packet can leave GRO with a nonzero inner offset. If
it reaches a root qdisc without a TC miniq reset, a mirred redirect
can treat that offset as a fragment MRU while act_ct is registered.
This drops encapsulated traffic. A burst can emit skb_warn_bad_offload
and panic with panic_on_warn=1. A chain miss after an earlier CT NAT
pass can export inherited NAT bits even when its classifier runs no CT
action. TCP's tx.delivered byte can also appear as post_ct at a root
flower qdisc before a CT action.

Move GRO's network offsets into the old proto/pad space, its flags to
bytes 40-43, and proto to bytes 44-45. Reserve bytes 28-31 and 36-39
for TC metadata. Keep the leading GRO union 16 bytes on 32-bit builds
and assert the offsets and TC non-overlap at build time. GRO normal,
held and elided paths then leave valid TC status, zone and MRU
untouched, without adding stores at the stack handoff.

Preserving byte 30 also preserves NAT result bits across a redirect
through another device's GRO. A later non-NAT ct action must not
inherit NAT history from a previous classifier invocation. Clear the
SNAT and DNAT results at the start of each miniq pass, alongside
post_ct and MRU, and when ct clear discards conntrack state. Keep NAT
results set earlier in the same classifier invocation, including
across goto chains.

A RED mark qevent can return its skb to a child qdisc. Mark the start
of each classifier invocation without clearing incoming CT metadata,
so a qevent with no CT action preserves that status for its child.
The first CT action in the invocation clears inherited post_ct and
NAT results; later CT actions retain results from the same invocation.
Export CT fields on a chain miss only when that invocation executed CT,
while preserving the existing MRU export.

TCP-owned data may occupy post_ct's control-block byte even after GRO.
Record whether CT produced the control-block status in a separate skb
header bit. Flower and chain-miss exports require that bit before using
post_ct, NAT results or zone. New packets start with it clear, skb copies
retain it, and a new miniq pass or CT clear resets it.

Kernels with the pre-b2a38f6df9da layout, including 6.12.y, need a
separate fix for the MRU/checksum overlap introduced by 386f0cffae46.
This GRO relocation applies to the post-b2a38f6df9da layout only.

An unprivileged user with a user namespace can construct the veth and
qdisc chain that triggers the packet loss when act_ct is registered.
A reproducer is available on request.

This bug was found and the fix prepared with AI coding tools (OpenAI
Codex agents, with review by Claude).

Fixes: b2a38f6df9da ("net_sched: make room for (struct qdisc_skb_cb)->pkt_segs")
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Changes in v3:
- Fix kernel-doc warnings reported by the netdev kdoc check.

v2: https://lore.kernel.org/r/20261211-gro-tc-meta-v2-1-f658c62d6606@certik.com

Changes in v2:
- Record that the older MRU/checksum alias needs a layout-specific fix.
- Preserve CT status through RED mark qevents with no CT action, while
  clearing inherited status at the first CT action in each classifier call.
- Suppress inherited CT and NAT fields on a no-CT goto-chain miss without
  changing the MRU export or the skb status seen by a RED child.
- Validate CT status outside skb->cb so TCP's tx.delivered byte cannot
  create a false root flower match.
- Check every written GRO range directly against CT flags, zone and MRU.
- The changes above follow the Sashiko AI review of v1.

v1: https://lore.kernel.org/r/20261209-gro-tc-meta-v1-1-06e53a77c4ae@certik.com

Tested on v3: kernel-doc -Wall -none on all eight touched files, W=1
builds of the five touched objects on x86_64 and i386, and strict
checkpatch and patch application on the refreshed net tip. The guest
reproducers were not re-run for the documentation-only v3 changes.

Tested on v2 with net 035e85510185 base and v2 x86_64 KVM images. The
RED no-CT goto miss exported DNAT on base and zero CT/NAT fields on
v2. The TCP root flower case counted 45 false tracked/invalid packets
on base and zero on v2. The MRU panic control warned on base and
completed without a warning on v2. MRU, CT, NAT, RED qevent and RED
child reproducers passed on both images. V2 preserved same-pass SNAT.
Both images passed 110 flower and nine RED TDC cases and rejected
private root CT binding.

 include/linux/skbuff.h    |  2 ++
 include/net/gro.h         | 32 +++++++++++++++++++-------------
 include/net/sch_generic.h |  9 ++++++---
 net/core/dev.c            |  3 +++
 net/core/gro.c            | 35 +++++++++++++++++++++++++++++++++++
 net/sched/act_ct.c        | 12 ++++++++++++
 net/sched/cls_api.c       | 13 +++++++++----
 net/sched/cls_flower.c    |  4 ++--
 8 files changed, 88 insertions(+), 22 deletions(-)

diff --git a/include/linux/skbuff.h b/include/linux/skbuff.h
index cf6a8e64b403..3fdc2b825723 100644
--- a/include/linux/skbuff.h
+++ b/include/linux/skbuff.h
@@ -829,6 +829,7 @@ enum skb_tstamp_type {
  *	@_nfct: Associated connection, if any (with nfctinfo bits)
  *	@skb_iif: ifindex of device we arrived on
  *	@tc_depth: counter for packet duplication
+ *	@tc_ct_valid: traffic control connection tracking metadata is valid
  *	@tc_index: Traffic control index
  *	@hash: the packet hash
  *	@queue_mapping: Queue mapping for multiqueue devices
@@ -1039,6 +1040,7 @@ struct sk_buff {
 #endif
 	__u8			unreadable:1;
 	__u8			tc_depth:2;
+	__u8			tc_ct_valid:1;
 #if defined(CONFIG_NET_SCHED) || defined(CONFIG_NET_XGRESS)
 	__u16			tc_index;	/* traffic control index */
 #endif
diff --git a/include/net/gro.h b/include/net/gro.h
index 7a19d4486456..89e971d41d31 100644
--- a/include/net/gro.h
+++ b/include/net/gro.h
@@ -31,6 +31,8 @@ struct napi_gro_cb {
 			/* jiffies when first packet was created/queued */
 			unsigned long age;
 		};
+
+		u8 prefix[16];
 	};
 
 	/* This indicates where we are processing relative to skb->data. */
@@ -42,10 +44,21 @@ struct napi_gro_cb {
 	/* Number of segments aggregated. */
 	u16	count;
 
-	/* Used in ipv6_gro_receive() and foo-over-udp and esp-in-udp */
-	u16	proto;
+	/* L3 offsets */
+	union {
+		struct {
+			u16 network_offset;
+			u16 inner_network_offset;
+		};
+		u16 network_offsets[2];
+	};
 
-	u16	pad;
+	u32	pad0;
+
+	/* used to support CHECKSUM_COMPLETE for tunneling protocols */
+	__wsum	csum;
+
+	u32	pad1;
 
 /* Used in napi_gro_cb::free */
 #define NAPI_GRO_FREE             1
@@ -84,17 +97,10 @@ struct napi_gro_cb {
 		u8	is_flist:1;
 	);
 
-	/* used to support CHECKSUM_COMPLETE for tunneling protocols */
-	__wsum	csum;
+	/* Used in ipv6_gro_receive() and foo-over-udp and esp-in-udp */
+	u16	proto;
 
-	/* L3 offsets */
-	union {
-		struct {
-			u16 network_offset;
-			u16 inner_network_offset;
-		};
-		u16 network_offsets[2];
-	};
+	u16	pad;
 };
 
 #define NAPI_GRO_CB(skb) ((struct napi_gro_cb *)(skb)->cb)
diff --git a/include/net/sch_generic.h b/include/net/sch_generic.h
index 1acaadb3e2cf..f5ff9684aea2 100644
--- a/include/net/sch_generic.h
+++ b/include/net/sch_generic.h
@@ -460,9 +460,12 @@ struct qdisc_skb_cb {
 	unsigned char		data[QDISC_CB_PRIV_LEN];
 
 	u16			slave_dev_queue_mapping;
-	u8			post_ct:1;
-	u8			post_ct_snat:1;
-	u8			post_ct_dnat:1;
+	struct_group(ct_flags,
+		u8	post_ct:1;
+		u8	post_ct_snat:1;
+		u8	post_ct_dnat:1;
+		u8	post_ct_seen:1;
+	);
 };
 
 typedef void tcf_chain_head_change_t(struct tcf_proto *tp_head, void *priv);
diff --git a/net/core/dev.c b/net/core/dev.c
index fc8b79d604ce..3c05c6eefe44 100644
--- a/net/core/dev.c
+++ b/net/core/dev.c
@@ -4631,6 +4631,9 @@ static int tc_run(struct tcx_entry *entry, struct sk_buff *skb,
 
 	tc_skb_cb(skb)->mru = 0;
 	qdisc_skb_cb(skb)->post_ct = false;
+	qdisc_skb_cb(skb)->post_ct_snat = false;
+	qdisc_skb_cb(skb)->post_ct_dnat = false;
+	skb->tc_ct_valid = false;
 	tcf_set_drop_reason(skb, *drop_reason);
 
 	mini_qdisc_bstats_cpu_update(miniq, skb);
diff --git a/net/core/gro.c b/net/core/gro.c
index 1241b23d66ef..1f9c5cb2b9f5 100644
--- a/net/core/gro.c
+++ b/net/core/gro.c
@@ -1,12 +1,20 @@
 // SPDX-License-Identifier: GPL-2.0-or-later
 #include <net/psp.h>
 #include <net/gro.h>
+#include <net/sch_generic.h>
 #include <net/dst_metadata.h>
 #include <net/busy_poll.h>
 #include <trace/events/net.h>
 #include <linux/skbuff_ref.h>
 
 #define MAX_GRO_SKBS 8
+#define GRO_TC_OVERLAP(gro_field, tc_field) \
+	BUILD_BUG_ON(offsetof(struct napi_gro_cb, gro_field) < \
+		     offsetof(struct tc_skb_cb, tc_field) + \
+		     sizeof_field(struct tc_skb_cb, tc_field) && \
+		     offsetof(struct tc_skb_cb, tc_field) < \
+		     offsetof(struct napi_gro_cb, gro_field) + \
+		     sizeof_field(struct napi_gro_cb, gro_field))
 
 static DEFINE_SPINLOCK(offload_lock);
 
@@ -283,6 +291,33 @@ static void gro_complete(struct gro_node *gro, struct sk_buff *skb)
 	int err = -ENOENT;
 
 	BUILD_BUG_ON(sizeof(struct napi_gro_cb) > sizeof(skb->cb));
+	BUILD_BUG_ON(offsetof(struct napi_gro_cb, network_offsets) != 24);
+	BUILD_BUG_ON(offsetof(struct napi_gro_cb, zeroed) != 40);
+	BUILD_BUG_ON(offsetof(struct napi_gro_cb, proto) != 44);
+	GRO_TC_OVERLAP(prefix, qdisc_cb.ct_flags);
+	GRO_TC_OVERLAP(data_offset, qdisc_cb.ct_flags);
+	GRO_TC_OVERLAP(flush, qdisc_cb.ct_flags);
+	GRO_TC_OVERLAP(count, qdisc_cb.ct_flags);
+	GRO_TC_OVERLAP(network_offsets, qdisc_cb.ct_flags);
+	GRO_TC_OVERLAP(csum, qdisc_cb.ct_flags);
+	GRO_TC_OVERLAP(zeroed, qdisc_cb.ct_flags);
+	GRO_TC_OVERLAP(proto, qdisc_cb.ct_flags);
+	GRO_TC_OVERLAP(prefix, zone);
+	GRO_TC_OVERLAP(data_offset, zone);
+	GRO_TC_OVERLAP(flush, zone);
+	GRO_TC_OVERLAP(count, zone);
+	GRO_TC_OVERLAP(network_offsets, zone);
+	GRO_TC_OVERLAP(csum, zone);
+	GRO_TC_OVERLAP(zeroed, zone);
+	GRO_TC_OVERLAP(proto, zone);
+	GRO_TC_OVERLAP(prefix, mru);
+	GRO_TC_OVERLAP(data_offset, mru);
+	GRO_TC_OVERLAP(flush, mru);
+	GRO_TC_OVERLAP(count, mru);
+	GRO_TC_OVERLAP(network_offsets, mru);
+	GRO_TC_OVERLAP(csum, mru);
+	GRO_TC_OVERLAP(zeroed, mru);
+	GRO_TC_OVERLAP(proto, mru);
 
 	if (NAPI_GRO_CB(skb)->count == 1) {
 		skb_shinfo(skb)->gso_size = 0;
diff --git a/net/sched/act_ct.c b/net/sched/act_ct.c
index 7602733d7f6b..e8cdad541372 100644
--- a/net/sched/act_ct.c
+++ b/net/sched/act_ct.c
@@ -1003,8 +1003,19 @@ TC_INDIRECT_SCOPE int tcf_ct_act(struct sk_buff *skb, const struct tc_action *a,
 	tcf_lastuse_update(&c->tcf_tm);
 	tcf_action_update_bstats(&c->common, skb);
 
+	if (!qdisc_skb_cb(skb)->post_ct_seen) {
+		qdisc_skb_cb(skb)->post_ct = false;
+		qdisc_skb_cb(skb)->post_ct_snat = false;
+		qdisc_skb_cb(skb)->post_ct_dnat = false;
+		qdisc_skb_cb(skb)->post_ct_seen = true;
+		skb->tc_ct_valid = false;
+	}
+
 	if (clear) {
 		qdisc_skb_cb(skb)->post_ct = false;
+		qdisc_skb_cb(skb)->post_ct_snat = false;
+		qdisc_skb_cb(skb)->post_ct_dnat = false;
+		skb->tc_ct_valid = false;
 		ct = nf_ct_get(skb, &ctinfo);
 		if (ct) {
 			nf_reset_ct(skb);
@@ -1144,6 +1155,7 @@ TC_INDIRECT_SCOPE int tcf_ct_act(struct sk_buff *skb, const struct tc_action *a,
 	skb_push_rcsum(skb, nh_ofs);
 
 	qdisc_skb_cb(skb)->post_ct = true;
+	skb->tc_ct_valid = true;
 	tc_skb_cb(skb)->zone = p->zone;
 out_clear:
 	if (defrag)
diff --git a/net/sched/cls_api.c b/net/sched/cls_api.c
index bd0d635fe3fe..50cfe746c788 100644
--- a/net/sched/cls_api.c
+++ b/net/sched/cls_api.c
@@ -1825,6 +1825,7 @@ int tcf_classify(struct sk_buff *skb,
 #if !IS_ENABLED(CONFIG_NET_TC_SKB_EXT)
 	u32 last_executed_chain = 0;
 
+	qdisc_skb_cb(skb)->post_ct_seen = false;
 	return __tcf_classify(skb, tp, tp, res, compat_mode, NULL, 0,
 			      &last_executed_chain);
 #else
@@ -1835,6 +1836,7 @@ int tcf_classify(struct sk_buff *skb,
 	int act_index = 0;
 	int ret;
 
+	qdisc_skb_cb(skb)->post_ct_seen = false;
 	if (block) {
 		ext = skb_ext_find(skb, TC_SKB_EXT);
 
@@ -1887,10 +1889,13 @@ int tcf_classify(struct sk_buff *skb,
 			}
 			ext->chain = last_executed_chain;
 			ext->mru = cb->mru;
-			ext->post_ct = qdisc_skb_cb(skb)->post_ct;
-			ext->post_ct_snat = qdisc_skb_cb(skb)->post_ct_snat;
-			ext->post_ct_dnat = qdisc_skb_cb(skb)->post_ct_dnat;
-			ext->zone = cb->zone;
+			ext->post_ct = qdisc_skb_cb(skb)->post_ct_seen &&
+				skb->tc_ct_valid && qdisc_skb_cb(skb)->post_ct;
+			ext->post_ct_snat = ext->post_ct &&
+				qdisc_skb_cb(skb)->post_ct_snat;
+			ext->post_ct_dnat = ext->post_ct &&
+				qdisc_skb_cb(skb)->post_ct_dnat;
+			ext->zone = ext->post_ct ? cb->zone : 0;
 		}
 	}
 
diff --git a/net/sched/cls_flower.c b/net/sched/cls_flower.c
index 7b5a14cbddfa..1e2696470993 100644
--- a/net/sched/cls_flower.c
+++ b/net/sched/cls_flower.c
@@ -322,8 +322,8 @@ TC_INDIRECT_SCOPE int fl_classify(struct sk_buff *skb,
 				  struct tcf_result *res)
 {
 	struct cls_fl_head *head = rcu_dereference_bh(tp->root);
-	bool post_ct = qdisc_skb_cb(skb)->post_ct;
-	u16 zone = tc_skb_cb(skb)->zone;
+	bool post_ct = skb->tc_ct_valid && qdisc_skb_cb(skb)->post_ct;
+	u16 zone = post_ct ? tc_skb_cb(skb)->zone : 0;
 	struct fl_flow_key skb_key;
 	struct fl_flow_mask *mask;
 	struct cls_fl_filter *f;

base-commit: 57f37cc793dcbf3dc40dd35493c128e2577eadd2
