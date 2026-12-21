From: Vincent Jardin <vjardin@free.fr>
Date: Mon, 21 Dec 2026 23:37:54 +0100
Subject: [PATCH RFC net-next 1/2] vxlan: add an option to send the mark as
 GBP in collect metadata mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-for-upstream-vxlan-gbp-src-v1-v1-1-66700760c020@free.fr>
References: <20261221-for-upstream-vxlan-gbp-src-v1-v1-0-66700760c020@free.fr>
In-Reply-To: <20261221-for-upstream-vxlan-gbp-src-v1-v1-0-66700760c020@free.fr>
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Shuah Khan <shuah@kernel.org>
Cc: netdev@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Ido Schimmel <idosch@nvidia.com>, 
 Nikolay Aleksandrov <razor@blackwall.org>, 
 Matthieu Baerts <matttbe@kernel.org>, Vincent Jardin <vjardin@free.fr>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892680; l=5061;
 i=vjardin@free.fr; s=20260525; h=from:subject:message-id;
 bh=qG+t5tpdPownxcB5XnINaIc1i7wO9cGrrM1OC4zp71s=;
 b=OYX+QokRyvnzUkGQ1OfUiyGk/bcPTPafwW2hTN42u57yL2a8m3eCMlU657bAYyVJWiGrqWRIN
 Kk/pOXF89znBkXZ57zz+iP8lfWsAa8pFtdef/CNA8Nxt3MMOhSjuFb7
X-Developer-Key: i=vjardin@free.fr; a=ed25519;
 pk=hppgLeFpGpKOi7LNwGEZ4jOYofJCoGd4Jf1ltAabiLw=
X-Endpoint-Received: by B4 Relay for vjardin@free.fr/20260525 with auth_id=871
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In collect metadata mode, the Group Policy ID of a routed packet comes
only from the VXLAN option of its tunnel metadata, never from its mark.

Two hosts behind the same VTEP, in groups 100 and 200, that send to the
same remote prefix thus send the same group: the receiving VTEP cannot
filter them by sender, as micro-segmentation needs.

Add IFLA_VXLAN_GBP_SRC for a device in collect metadata mode:
- VXLAN_GBP_SRC_MARK: the device sends the mark of a packet whose
  tunnel metadata has no VXLAN option, as it already does for a
  bridged packet
- VXLAN_GBP_SRC_NONE, the default: the current behavior is kept
The option needs both GBP and collect metadata mode. With
VXLAN_GBP_SRC_MARK, a rule of the sending VTEP can then mark the
packets by source.

Signed-off-by: Vincent Jardin <vjardin@free.fr>
---
 drivers/net/vxlan/vxlan_core.c | 20 ++++++++++++++++++++
 include/net/vxlan.h            |  1 +
 include/uapi/linux/if_link.h   |  8 ++++++++
 3 files changed, 29 insertions(+)

diff --git a/drivers/net/vxlan/vxlan_core.c b/drivers/net/vxlan/vxlan_core.c
index 33a5fabfe7bf..4d5b93eec7d8 100644
--- a/drivers/net/vxlan/vxlan_core.c
+++ b/drivers/net/vxlan/vxlan_core.c
@@ -2500,6 +2500,8 @@ void vxlan_xmit_one(struct sk_buff *skb, struct net_device *dev,
 			if (info->options_len < sizeof(*md))
 				goto drop;
 			md = ip_tunnel_info_opts(info);
+		} else if (cfg->gbp_src == VXLAN_GBP_SRC_MARK) {
+			md->gbp = skb->mark;
 		}
 		ttl = info->key.ttl;
 		tos = info->key.tos;
@@ -3554,6 +3556,8 @@ static const struct nla_policy vxlan_policy[IFLA_VXLAN_MAX + 1] = {
 	[IFLA_VXLAN_LABEL_POLICY]       = NLA_POLICY_MAX(NLA_U32, VXLAN_LABEL_MAX),
 	[IFLA_VXLAN_RESERVED_BITS] = NLA_POLICY_EXACT_LEN(sizeof(struct vxlanhdr)),
 	[IFLA_VXLAN_MC_ROUTE]		= NLA_POLICY_MAX(NLA_U8, 1),
+	[IFLA_VXLAN_GBP_SRC]		= NLA_POLICY_MAX(NLA_U32,
+							 VXLAN_GBP_SRC_MAX),
 };
 
 static int vxlan_validate(struct nlattr *tb[], struct nlattr *data[],
@@ -3945,6 +3949,14 @@ static int vxlan_config_validate(struct net *src_net, struct vxlan_config *conf,
 		return -EINVAL;
 	}
 
+	if (conf->gbp_src &&
+	    (conf->flags & (VXLAN_F_GBP | VXLAN_F_COLLECT_METADATA)) !=
+	    (VXLAN_F_GBP | VXLAN_F_COLLECT_METADATA)) {
+		NL_SET_ERR_MSG(extack,
+			       "GBP source needs GBP and collect metadata mode");
+		return -EINVAL;
+	}
+
 	if (conf->remote_ifindex) {
 		struct net_device *lowerdev;
 
@@ -4293,6 +4305,8 @@ static int vxlan_nl2conf(struct nlattr *tb[], struct nlattr *data[],
 			     IPV6_FLOWLABEL_MASK;
 	if (data[IFLA_VXLAN_LABEL_POLICY])
 		conf->label_policy = nla_get_u32(data[IFLA_VXLAN_LABEL_POLICY]);
+	if (data[IFLA_VXLAN_GBP_SRC])
+		conf->gbp_src = nla_get_u32(data[IFLA_VXLAN_GBP_SRC]);
 
 	if (data[IFLA_VXLAN_LEARNING]) {
 		err = vxlan_nl2flag(conf, data, IFLA_VXLAN_LEARNING,
@@ -4710,6 +4724,7 @@ static size_t vxlan_get_size(const struct net_device *dev)
 		nla_total_size(sizeof(__u8)) +	/* IFLA_VXLAN_DF */
 		nla_total_size(sizeof(__be32)) + /* IFLA_VXLAN_LABEL */
 		nla_total_size(sizeof(__u32)) +  /* IFLA_VXLAN_LABEL_POLICY */
+		nla_total_size(sizeof(__u32)) +  /* IFLA_VXLAN_GBP_SRC */
 		nla_total_size(sizeof(__u8)) +	/* IFLA_VXLAN_LEARNING */
 		nla_total_size(sizeof(__u8)) +	/* IFLA_VXLAN_PROXY */
 		nla_total_size(sizeof(__u8)) +	/* IFLA_VXLAN_RSC */
@@ -4823,6 +4838,11 @@ static int vxlan_fill_info(struct sk_buff *skb, const struct net_device *dev)
 	    nla_put_flag(skb, IFLA_VXLAN_GBP))
 		goto nla_put_failure;
 
+	if ((cfg->flags & (VXLAN_F_GBP | VXLAN_F_COLLECT_METADATA)) ==
+	    (VXLAN_F_GBP | VXLAN_F_COLLECT_METADATA) &&
+	    nla_put_u32(skb, IFLA_VXLAN_GBP_SRC, cfg->gbp_src))
+		goto nla_put_failure;
+
 	if (cfg->flags & VXLAN_F_GPE &&
 	    nla_put_flag(skb, IFLA_VXLAN_GPE))
 		goto nla_put_failure;
diff --git a/include/net/vxlan.h b/include/net/vxlan.h
index c3c9f2ccc3d1..3e83182b20dd 100644
--- a/include/net/vxlan.h
+++ b/include/net/vxlan.h
@@ -222,6 +222,7 @@ struct vxlan_config {
 	u8				ttl;
 	__be32				label;
 	enum ifla_vxlan_label_policy	label_policy;
+	enum ifla_vxlan_gbp_src		gbp_src;
 	u32				flags;
 	unsigned long			age_interval;
 	unsigned int			addrmax;
diff --git a/include/uapi/linux/if_link.h b/include/uapi/linux/if_link.h
index 245b36204525..f5322d3e36d2 100644
--- a/include/uapi/linux/if_link.h
+++ b/include/uapi/linux/if_link.h
@@ -1464,6 +1464,7 @@ enum {
 	IFLA_VXLAN_LABEL_POLICY, /* IPv6 flow label policy; ifla_vxlan_label_policy */
 	IFLA_VXLAN_RESERVED_BITS,
 	IFLA_VXLAN_MC_ROUTE,
+	IFLA_VXLAN_GBP_SRC, /* GBP source; ifla_vxlan_gbp_src */
 	__IFLA_VXLAN_MAX
 };
 #define IFLA_VXLAN_MAX	(__IFLA_VXLAN_MAX - 1)
@@ -1488,6 +1489,13 @@ enum ifla_vxlan_label_policy {
 	VXLAN_LABEL_MAX = __VXLAN_LABEL_END - 1,
 };
 
+enum ifla_vxlan_gbp_src {
+	VXLAN_GBP_SRC_NONE = 0,
+	VXLAN_GBP_SRC_MARK = 1,
+	__VXLAN_GBP_SRC_END,
+	VXLAN_GBP_SRC_MAX = __VXLAN_GBP_SRC_END - 1,
+};
+
 /* GENEVE section */
 enum {
 	IFLA_GENEVE_UNSPEC,

-- 
2.43.0

