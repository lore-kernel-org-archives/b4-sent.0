From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 21 Dec 2026 11:18:42 -0600
Subject: [PATCH net v2] r8152: Initialize the read buffer in
 generic_ocp_read()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-kbug-l2877-v2-1-ec21f8d8e4fb@illinois.edu>
X-B4-Tracking: v=1; b=H4sIAHFfKWsC/22NwQ6CMBBEf4Xs2ZpuQVo9+R+Ggy0LrJLWtEA0h
 H8X8OpxJm/ezJAoMiW4ZDNEmjhx8GtQhwxcd/ctCa7XDEqqEhUW4mnHVvTKaC1QSVueylrmiLA
 OXpEafu+yG3gaoPqVabQPcsOm2bCO0xDiZ7+ccIf/2ScUKIw7W5NrbGSBV+579oHTkeoRqmVZv
 pkqBO2+AAAA
X-Change-ID: 20261214-kbug-l2877-120b656d0311
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: hayeswang <hayeswang@realtek.com>, linux-usb@vger.kernel.org, 
 netdev@vger.kernel.org, Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797873521; l=2446;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=9VZ6Ubo2rT+oRZFM1/3YxsyMUkxg8V8kZ5SgyOXsTsU=;
 b=V+Xh1ZjXklCI1lHVP922xSILuwf6YQ7C+2XI71G7FK7hJNK0esHozOpj/EZDwn/h/i6UnV7YA
 irdR6VEf/knAdmmp+y0vAoP6U7Zp7zCyQ5wVf33pFqgw86skvXjTsKT
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

generic_ocp_read() returns without writing the caller's buffer when
the device is inaccessible, the arguments are invalid or kmalloc()
fails, and get_registers() copies uninitialized memory after a short
transfer. Callers such as ocp_read_word() and
rtl8152_get_ethtool_stats() ignore the result, so stack or heap
contents reach user space, for example via ethtool -S.

Zero the buffer before reading and allocate the bounce buffer with
kzalloc(). Zero is what kernels with INIT_STACK_ALL_ZERO see today.
The 0xff used for failed transfers since commit f53a7ad18959 ("r8152:
Set memory to all 0xFFs on failed reg reads") would make busy-bit
polls time out on an inaccessible device.

Found by a static analysis tool.

Fixes: ac718b69301c ("net/usb: new driver for RTL8152")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
Changes in v2:
- Zero the buffer in generic_ocp_read() and use kzalloc() for the
  bounce buffer in get_registers(), instead of initializing only the
  ethtool stats buffer, so every caller is covered (Sashiko review)
- v1: https://lore.kernel.org/all/20261214-kbug-l2877-v1-1-8c9b8371f041@illinois.edu/

The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): drivers/net/usb/r8152.o;
  no new warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 drivers/net/usb/r8152.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/net/usb/r8152.c b/drivers/net/usb/r8152.c
index d3bb7ee9c9bf..c2892b33b482 100644
--- a/drivers/net/usb/r8152.c
+++ b/drivers/net/usb/r8152.c
@@ -1372,7 +1372,7 @@ int get_registers(struct r8152 *tp, u16 value, u16 index, u16 size, void *data)
 	int ret;
 	void *tmp;
 
-	tmp = kmalloc(size, GFP_KERNEL);
+	tmp = kzalloc(size, GFP_KERNEL);
 	if (!tmp)
 		return -ENOMEM;
 
@@ -1421,6 +1421,10 @@ static int generic_ocp_read(struct r8152 *tp, u16 index, u16 size,
 	u16 limit = 64;
 	int ret = 0;
 
+	/* Most callers ignore errors, so do not hand them stack contents */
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

