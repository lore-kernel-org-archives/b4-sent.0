From: Jeronimo Garcia <garciaj.uk@gmail.com>
Date: Sun, 20 Dec 2026 14:07:22 +0000
Subject: [PATCH] isa: Fix kernel-doc parameter name in max_num_isa_dev()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-isa-kdoc-param-v1-1-42b96267353d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQ6CMAyA4VchPduk7KDiqxAO3ValEIGsYEzI3
 t2Bx+/w/zuYJBWDR7VDko+azlNBfakg9Dy9BDUWgyN3rZ0jVGMc4xxw4cRv9ESN3H28MQUo0ZL
 kqd9z2HZ/2+YHCetxgZx/t8e5WXIAAAA=
X-Change-ID: 20261220-isa-kdoc-param-b009e8bd7a0c
To: William Breathitt Gray <wbg@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-kernel@vger.kernel.org, Jeronimo Garcia <garciaj.uk@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797775641; l=1182;
 i=garciaj.uk@gmail.com; s=20261220; h=from:subject:message-id;
 bh=058uA/+jzPM8JqYULcfpKiymNvcGDyK+X+Z1OHnxE1c=;
 b=T+m41e1o+sWXHzvo/slVGxA+DU6RRLBQe467L4bf/2fRKdzgcqPvvLZxeZRV2LyWrXzi87jhA
 erCtkUQzbHPBLG/T86EUoIGLU3pGe+gbxPWZjdsUd9eQNTF0InOanPV
X-Developer-Key: i=garciaj.uk@gmail.com; a=ed25519;
 pk=BS3LSKjxjNIWqCpNdAb7AJ5YUhoJ9gmzZqnjKAr31rU=
X-Endpoint-Received: by B4 Relay for garciaj.uk@gmail.com/20261220 with auth_id=1938
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The kernel-doc for max_num_isa_dev() names its parameter
@__ida_dev_ext, but the macro argument is __isa_dev_ext. That makes
scripts/kernel-doc -Wall complain about a missing description and an
excess one. Just fix the name in the comment.

Fixes: d9a9c6172d1c ("isa: Implement the max_num_isa_dev macro")
Signed-off-by: Jeronimo Garcia <garciaj.uk@gmail.com>
---
 include/linux/isa.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/include/linux/isa.h b/include/linux/isa.h
index 4fbbf5e36e08..47770815353f 100644
--- a/include/linux/isa.h
+++ b/include/linux/isa.h
@@ -93,7 +93,7 @@ module_isa_driver_exit(__isa_driver)
 
 /**
  * max_num_isa_dev() - Maximum possible number registered of an ISA device
- * @__ida_dev_ext: ISA device address extent
+ * @__isa_dev_ext: ISA device address extent
  *
  * The highest base address possible for an ISA device is 0x3FF; this results in
  * 1024 possible base addresses. Dividing the number of possible base addresses

---
base-commit: 1e61db4fe7c354e8414e0ea90424301678ab0d41
change-id: 20261220-isa-kdoc-param-b009e8bd7a0c

Best regards,
--  
Jeronimo Garcia <garciaj.uk@gmail.com>

