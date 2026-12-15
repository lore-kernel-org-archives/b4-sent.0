From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 14 Dec 2026 21:30:12 -0600
Subject: [PATCH net] r8152: Initialize the tally counters in
 rtl8152_get_ethtool_stats()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-kbug-l2877-v1-1-8c9b8371f041@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAES0IGsC/yWMwQ6CMBAFf4W8M026qxbDrxAOFFZcNYW0YEwI/
 27R40wysyFJVEmoiw1R3pp0ChmoLNDfuzCK0SEz2LIjprN5+nU0L75WlSG23l3cYE9EyMEc5aa
 f36xBkAXtX6bVP6Rfjg32/QukDKLXcwAAAA==
X-Change-ID: 20261214-kbug-l2877-120b656d0311
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: hayeswang <hayeswang@realtek.com>, linux-usb@vger.kernel.org, 
 netdev@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797305415; l=1527;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=TDmNEZaBqlO72t5K85ncEL4bmPjzlwtPo3ckNcwy1PU=;
 b=2HHP12oGC/CkGli4lg4wI4YWzELpMbXADkiMDbtQSAlm0cl3heP8IOKBlHhuaNaihESeNG/cL
 6Yy1Z2GwzpmAXaXC5bpSf10dgf/cc9QSYBuPpCZwnvr3+TG/9dGiSF7
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rtl8152_get_ethtool_stats() ignores the return value of
generic_ocp_read(), which returns -ENODEV without writing the buffer
when the device is inaccessible or unplugged. The uninitialized on-stack
tally is then copied into the statistics returned to user space, leaking
64 bytes of kernel stack. Zero-initialize the structure.

Found by a static analysis tool.

Fixes: 4f1d4d54f99e ("r8152: support dumping the hw counters")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): drivers/net/usb/r8152.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/usb/r8152.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/usb/r8152.c b/drivers/net/usb/r8152.c
index d3bb7ee9c9bf..d514509541a3 100644
--- a/drivers/net/usb/r8152.c
+++ b/drivers/net/usb/r8152.c
@@ -9075,7 +9075,7 @@ static void rtl8152_get_ethtool_stats(struct net_device *dev,
 				      struct ethtool_stats *stats, u64 *data)
 {
 	struct r8152 *tp = netdev_priv(dev);
-	struct tally_counter tally;
+	struct tally_counter tally = {};
 
 	if (usb_autopm_get_interface(tp->intf) < 0)
 		return;

---
base-commit: d473c03dba772d3e88a4f522dea2e954adaace0a
change-id: 20261214-kbug-l2877-120b656d0311

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

