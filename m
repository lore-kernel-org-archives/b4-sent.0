From: Weidong Wang <weidongw@illinois.edu>
Date: Thu, 24 Dec 2026 14:13:12 -0600
Subject: [PATCH net v3] r8152: Initialize the read buffer in
 generic_ocp_read()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-kbug-l2877-v3-1-6d078ed478bc@illinois.edu>
X-B4-Tracking: v=1; b=H4sIANd8LWsC/22NwQ6CMBBEf4X0bE13Qaie/A/jwZYFVkkxLRAN4
 d+FelHjcSbz3kwikGcK4pBMwtPIgTu3hHSTCNtcXE2SyyULVJgDQiZvZqhli7ooJKAy+S4vVQo
 gFuDuqeJHlJ2Eo16c32UYzJVsv2rWWcOh7/wzXo4Qx//sI0iQ2u6NTguoVAZHblt2HYctlUN0j
 /hBI3zRuNBkESpdasoq80PP8/wC60gOTfwAAAA=
X-Change-ID: 20261214-kbug-l2877-120b656d0311
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: hayeswang <hayeswang@realtek.com>, linux-usb@vger.kernel.org, 
 netdev@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798143191; l=2205;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=uNNu5vv0a+RA2mpXMOmi07xrsWvj/R2Ef3vrXWM3yxc=;
 b=J1KNT54dNbxgVw3dnRJeIwblISrB8lGVIEMAGyHLf9WdC4tj1NQCUp+6opf2cbj3mP/2YzVs1
 F6S/3UtenmuAIAiZ3FEUILV1vSxMVT/A/eE4TIKZH8psCAkVmUK9FJi
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

generic_ocp_read() returns without writing the caller's buffer when the
device is inaccessible, and get_registers() accepts a short transfer.
Most callers ignore the result, so stack or heap contents can reach user
space, for example via ethtool -S.

Zero the buffer before reading, and fail a short transfer with
-EREMOTEIO so that it gets the existing 0xff fill.

Found by a static analysis tool.

Fixes: ac718b69301c ("net/usb: new driver for RTL8152")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Changes in v3:
- Go back to kmalloc() and fail a short transfer with -EREMOTEIO, so
  that it gets the 0xff fill (Vadim Fedorenko, Sashiko).
- v1: https://lore.kernel.org/all/20261214-kbug-l2877-v1-1-8c9b8371f041@illinois.edu/
- v2: https://lore.kernel.org/all/20261221-kbug-l2877-v2-1-ec21f8d8e4fb@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): drivers/net/usb/r8152.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/usb/r8152.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/net/usb/r8152.c b/drivers/net/usb/r8152.c
index d3bb7ee9c9bf..631350c5bb85 100644
--- a/drivers/net/usb/r8152.c
+++ b/drivers/net/usb/r8152.c
@@ -1380,10 +1380,13 @@ int get_registers(struct r8152 *tp, u16 value, u16 index, u16 size, void *data)
 				RTL8152_REQ_GET_REGS, RTL8152_REQT_READ,
 				value, index, tmp, size, "read");
 
+	if (ret >= 0 && ret != size)
+		ret = -EREMOTEIO;
+
 	if (ret < 0)
 		memset(data, 0xff, size);
 	else
-		memcpy(data, tmp, size);
+		memcpy(data, tmp, ret);
 
 	kfree(tmp);
 
@@ -1421,6 +1424,9 @@ static int generic_ocp_read(struct r8152 *tp, u16 index, u16 size,
 	u16 limit = 64;
 	int ret = 0;
 
+	if (data)
+		memset(data, 0, size);
+
 	if (test_bit(RTL8152_INACCESSIBLE, &tp->flags))
 		return -ENODEV;
 

---
base-commit: d473c03dba772d3e88a4f522dea2e954adaace0a
change-id: 20261214-kbug-l2877-120b656d0311

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

