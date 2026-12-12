From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sat, 12 Dec 2026 16:04:27 +0800
Subject: [PATCH] HID: intel-ish-hid: ipc: Copy only buffer_length bytes in
 _ishtp_read()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-ishtp-read-tail-v1-1-4429d7a746a6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAoAHWsC/2WMTQoCMQxGrzJkbWBa1IJXERdpJmMjUoemijDM3
 W116fJ9P28Fk6JicBpWKPJS00du4HYDcKJ8FdSpMfjRH50fA6qlumARmrCS3jEeAgdHfmbZQ3s
 tRWZ9f43ny4/tGW/CtWv6IpIJxkKZU4/+hK2GbfsA+fRta5oAAAA=
X-Change-ID: 20261207-ishtp-read-tail-b57c71a2fce4
To: Jiri Kosina <jikos@kernel.org>, 
 Srinivas Pandruvada <srinivas.pandruvada@linux.intel.com>
Cc: Benjamin Tissoires <bentiss@kernel.org>, 
 Maoyi Xie <maoyixie.tju@gmail.com>, linux-input@vger.kernel.org, 
 Zhang Lixu <lixu.zhang@intel.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797062666; l=1845;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=lOO4ozBvQax0bCH6aIA6E1O8zlhFWUrm0HdqxXkqj9Y=;
 b=Rzc2/hI2bTF0upTo4+CnKAKD5ZYTw1v07AeYskgTDSIbP/ggiPITm83JZt6xWDLlbqwyw5Yh7
 I0xx6/W0oX7BaZSqVd+juVscr5lQyerYn/1w4Y7LDrlz+Xkw9NSYlb+
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

_ishtp_read() copies a fragment from the IPC registers in 32-bit words.
If the length is not a multiple of 4, the last store writes up to 3
bytes past buffer_length.

recv_ishtp_cl_msg() checks only that a client fragment fits in its
receive buffer. A fragment that reaches the end of the buffer can then
write past it. This only happens if the buffer size or an earlier
fragment length is not a multiple of 4.

Copy the last partial word with memcpy(), as mei_me_read_slots() does.

Found with a CodeQL-based static analysis tool that we are developing.
Reproduced in a userspace harness under AddressSanitizer. Not tested on
hardware.

Fixes: ae02e5d40d5f ("HID: intel-ish-hid: ipc layer")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/hid/intel-ish-hid/ipc/ipc.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/drivers/hid/intel-ish-hid/ipc/ipc.c b/drivers/hid/intel-ish-hid/ipc/ipc.c
index 1b2b0e05f7b7..67e5802c7a84 100644
--- a/drivers/hid/intel-ish-hid/ipc/ipc.c
+++ b/drivers/hid/intel-ish-hid/ipc/ipc.c
@@ -252,9 +252,16 @@ static int _ishtp_read(struct ishtp_device *dev, unsigned char *buffer,
 	uint32_t	msg_offs;
 
 	msg_offs = IPC_REG_ISH2HOST_MSG + sizeof(struct ishtp_msg_hdr);
-	for (i = 0; i < buffer_length; i += sizeof(uint32_t))
+	for (i = 0; i + sizeof(uint32_t) <= buffer_length;
+	     i += sizeof(uint32_t))
 		*r_buf++ = ish_reg_read(dev, msg_offs + i);
 
+	if (i < buffer_length) {
+		u32 tail = ish_reg_read(dev, msg_offs + i);
+
+		memcpy(r_buf, &tail, buffer_length - i);
+	}
+
 	return 0;
 }
 

---
base-commit: 47d0d5ce3cfca63a04eabcbeef7086d06240ff97
change-id: 20261207-ishtp-read-tail-b57c71a2fce4

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

