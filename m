From: Weidong Wang <weidongw@illinois.edu>
Date: Wed, 23 Dec 2026 12:15:30 -0600
Subject: [PATCH net] net: hns3: fix double free of skb when padding a
 tunnel frame fails
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-kbug-l3936-v1-1-93254c5ca4e1@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAMEPLGsC/yWMwQqDMBAFf0XeuYF1IwH7K6UHoxvdtqQlURHEf
 zdtjzMwsyNLUsm4VjuSrJr1HQvUlwr91MVRjA6FwcSuZrbm6ZfRvGxrnfHUUOBAzneEEnySBN1
 +sxuizLj/ZV78Q/r5u8FxnBp60D9zAAAA
X-Change-ID: 20261223-kbug-l3936-b040f2f06ba0
To: Jian Shen <shenjian15@huawei.com>, Jijie Shao <shaojijie@huawei.com>
Cc: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 netdev@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798049730; l=1649;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=EUUfACFDq5QMM0lBfmfxOAvXHP46DwLGH3SquS8/qGk=;
 b=PA0GhJh5oWCXYTqKTkO8V/Qca7fDlTvk8n/I1ZoTULMHGEcUEAO2Oj1HyHe6lJWOs0SYsJaRH
 QbpVY/W9pG5ApzA1x0sTXAWLUL/3L4ulwmWzXsSTKu2mI2DD/CaBOsZ
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

hns3_set_l4_csum_length() pads short frames with skb_put_padto(), which
frees the skb on failure. The error is returned up to
hns3_nic_net_xmit(), which frees the skb again. Use __skb_put_padto()
with free_on_error set to false.

Found by a static analysis tool.

Fixes: d18e81183b1c ("net: hns3: pad the short tunnel frame before sending to hardware")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1):
  drivers/net/ethernet/hisilicon/hns3/hns3_enet.o; no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/ethernet/hisilicon/hns3/hns3_enet.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ethernet/hisilicon/hns3/hns3_enet.c b/drivers/net/ethernet/hisilicon/hns3/hns3_enet.c
index d9583fa0d102..74711a922e3b 100644
--- a/drivers/net/ethernet/hisilicon/hns3/hns3_enet.c
+++ b/drivers/net/ethernet/hisilicon/hns3/hns3_enet.c
@@ -1430,7 +1430,8 @@ static int hns3_set_l4_csum_length(struct sk_buff *skb, union l4_hdr_info l4,
 		break;
 	case IPPROTO_UDP:
 		if (hns3_tunnel_csum_bug(skb)) {
-			int ret = skb_put_padto(skb, HNS3_MIN_TUN_PKT_LEN);
+			int ret = __skb_put_padto(skb, HNS3_MIN_TUN_PKT_LEN,
+						  false);
 
 			return ret ? ret : skb_checksum_help(skb);
 		}

---
base-commit: c7e9456f54e0ca943a63b627386add955565b9fb
change-id: 20261223-kbug-l3936-b040f2f06ba0

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

