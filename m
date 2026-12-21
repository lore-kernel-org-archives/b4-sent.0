From: Vincent Jardin <vjardin@free.fr>
Date: Mon, 21 Dec 2026 23:42:57 +0100
Subject: [PATCH RFC iproute2-next] ip: vxlan: add the gbp_src option
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-for-upstream-vxlan-gbp-src-v1-v1-1-ed0ab95c1367@free.fr>
X-B4-Tracking: v=1; b=H4sIAHCrKWsC/x3MQQrCMBBA0auUWTtgBlqKW8EDuJUuYjOpA5qES
 VoCpXc3unx/8XfIrMIZLt0OyptkiaHBnDqYXzYsjOKagc40GCKDPiquKRdl+8Gtvm3A5Zkw64y
 bwd65cRxsbzwRtEdS9lL//wfcb9dfk6RxLUwYuBaYjuMLUag3JIUAAAA=
To: David Ahern <dsahern@kernel.org>, 
 Stephen Hemminger <stephen@networkplumber.org>
Cc: netdev@vger.kernel.org, Ido Schimmel <idosch@nvidia.com>, 
 Nikolay Aleksandrov <razor@blackwall.org>, 
 Matthieu Baerts <matttbe@kernel.org>, Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892984; l=4224;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=vOaJJ+f0rs8ACNDfRVTVCIdO9KD9wXd+xxbjOL+rMwc=;
 b=Td7Mgp7NFTlNZi5tha8LsK7s2fdDe3SalYVxhTsnbdp3gD6giTxIezaVUEWnezqh7U6SMZU67
 KSCivMaIPPbBwYE4l2CHCG9h+hFmZ0FJHtbS9g4tZTUreYxzK+Dxrsi
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A VXLAN device with GBP in external mode sends a routed packet with
only the Group Policy ID of a VXLAN option of its tunnel metadata: the
group of the route, which every sender to that destination shares,
while micro-segmentation needs the group of the sender.

Add the gbp_src option for the kernel attribute IFLA_VXLAN_GBP_SRC:
with "gbp_src mark", the device sends the mark of a packet whose tunnel
metadata has no VXLAN option, so that a rule can give each sender its
group.

"gbp_src none" is the default.

  ip link add vx0 type vxlan external gbp gbp_src mark dstport 4789
  ip route add 198.51.100.0/24 encap ip id 100 dst 192.0.2.2 dev vx0

Signed-off-by: Vincent Jardin <vjardin@free.fr>
---
The kernel part is the series "vxlan: send the mark as GBP in collect
metadata mode", posted for net-next:

  https://lore.kernel.org/r/20261221-for-upstream-vxlan-gbp-src-v1-v1-0-66700760c020@free.fr

It adds IFLA_VXLAN_GBP_SRC to if_link.h. This patch does not update
the uAPI header. The selftest of that series, test_vxlan_gbp_src.sh,
uses this option.

The uAPI variant is here:

https://github.com/vjardin/iproute2/tree/vxlan-gbp-src-v1%2Buapi
---
 ip/iplink_vxlan.c     | 23 +++++++++++++++++++++++
 man/man8/ip-link.8.in | 24 ++++++++++++++++++++++++
 2 files changed, 47 insertions(+)

diff --git a/ip/iplink_vxlan.c b/ip/iplink_vxlan.c
index a6e95398..be39be3e 100644
--- a/ip/iplink_vxlan.c
+++ b/ip/iplink_vxlan.c
@@ -67,6 +67,7 @@ static void print_explain(FILE *f)
 		"		[ [no]remcsumtx ] [ [no]remcsumrx ]\n"
 		"		[ [no]localbypass ]\n"
 		"		[ [no]external ] [ gbp ] [ gpe ]\n"
+		"		[ gbp_src { none | mark } ]\n"
 		"		[ [no]vnifilter ]\n"
 		"		[ [no]mcroute ]\n"
 		"\n"
@@ -365,6 +366,19 @@ static int vxlan_parse_opt(struct link_util *lu, int argc, char **argv,
 			metadata = 0;
 			addattr8(n, 1024, IFLA_VXLAN_COLLECT_METADATA,
 				 metadata);
+		} else if (strcmp(*argv, "gbp_src") == 0) {
+			__u32 src;
+
+			NEXT_ARG();
+			check_duparg(&attrs, IFLA_VXLAN_GBP_SRC, "gbp_src",
+				     *argv);
+			if (strcmp(*argv, "none") == 0)
+				src = VXLAN_GBP_SRC_NONE;
+			else if (strcmp(*argv, "mark") == 0)
+				src = VXLAN_GBP_SRC_MARK;
+			else
+				invarg("gbp_src", *argv);
+			addattr32(n, 1024, IFLA_VXLAN_GBP_SRC, src);
 		} else if (!matches(*argv, "gbp")) {
 			check_duparg(&attrs, IFLA_VXLAN_GBP, *argv, *argv);
 			addattr_l(n, 1024, IFLA_VXLAN_GBP, NULL, 0);
@@ -633,6 +647,15 @@ static void vxlan_print_opt(struct link_util *lu, FILE *f, struct rtattr *tb[])
 
 	if (tb[IFLA_VXLAN_GBP])
 		print_null(PRINT_ANY, "gbp", "gbp ", NULL);
+	if (tb[IFLA_VXLAN_GBP_SRC]) {
+		__u32 src = rta_getattr_u32(tb[IFLA_VXLAN_GBP_SRC]);
+
+		if (src == VXLAN_GBP_SRC_MARK)
+			print_string(PRINT_ANY, "gbp_src", "gbp_src %s ",
+				     "mark");
+		else
+			print_string(PRINT_JSON, "gbp_src", NULL, "none");
+	}
 	if (tb[IFLA_VXLAN_GPE])
 		print_null(PRINT_ANY, "gpe", "gpe ", NULL);
 
diff --git a/man/man8/ip-link.8.in b/man/man8/ip-link.8.in
index 955f24dc..4a22b3cf 100644
--- a/man/man8/ip-link.8.in
+++ b/man/man8/ip-link.8.in
@@ -701,6 +701,8 @@ the following additional arguments are supported:
 ] [
 .B gbp
 ] [
+.BR gbp_src " { " none " | " mark " }"
+] [
 .B gpe
 ] [
 .RB [ no ] vnifilter
@@ -890,6 +892,28 @@ Example:
 
 .in -4
 
+.sp
+.BR gbp_src " { " none " | " mark " }"
+- selects the Group Policy ID of the packets that a device in
+.B external
+mode sends when their tunnel metadata has no VXLAN option, as with a route
+that has an
+.B encap ip
+without
+.BR vxlan_opts .
+With
+.BR none ,
+the default, they have no Group Policy ID. With
+.BR mark ,
+they have the mark of the packet, as the packets of a device that is not in
+.B external
+mode. A VXLAN option of the tunnel metadata is always preferred. Only
+supported together with the
+.B external
+and
+.B gbp
+keywords.
+
 .sp
 .B gpe
 - enables the Generic Protocol extension (VXLAN-GPE). Currently, this is

---
base-commit: 69369c5c2f627718637aa0af5f3bf4501860194e
change-id: 20261221-for-upstream-vxlan-gbp-src-v1-5dd886a51f22

Best regards,
-- 
Vincent Jardin <vjardin@free.fr>

