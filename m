From: Dave Airlie <airlied@redhat.com>
Date: Mon, 07 Dec 2026 13:28:38 +1000
Subject: [PATCH 8/8] nouveau/fsp: set mctp version 1.
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-nouveau-cleanups-v1-8-8f214108993f@redhat.com>
References: <20261207-nouveau-cleanups-v1-0-8f214108993f@redhat.com>
In-Reply-To: <20261207-nouveau-cleanups-v1-0-8f214108993f@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=876; i=airlied@redhat.com;
 h=from:subject:message-id; bh=KfuE1jYUh34aokftqIW3tF3NehGEN4ypoc/JxTJLWLs=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrFifmbTpi0AUtq69u/QTt+9YFw+M8QMYPTOOJD
 8ufKgvrnBmJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCaxYn5gAKCRAMdPNZecSG
 vnIrD/wIiBW3gLZhXLxqkW9dqRDmOjPWyLKkcGqusYMeJFQQXe6O90RFH9bZ66qwsZM/4b2mC/3
 NpBdoGlHp+alpN3z7+hjX+XvFeC6xpze9t7lD19seecM0jJItAvc+6th5PQVZPbyybEt4bouKEL
 MgQHQNICsRb6YpYLD0YaS26roLsLcSTyXxLQqjBUR+9U73zbt23QHyqOPL78G9QuYtMZiKkoH4i
 YAE8yeqrD2ppQ/OSD33EgL0qS5ysatA3qxomEPxI/Y5ytW/YIflid1u/RiIllPApF0CtnxH3yiS
 OAZWa6COeoRw5z4cZ9NAub5+/qDKUp6Z7NvGxj6g5mF/qwvE9NlLILUZ8ZnP/xaA1dD2byS3GQf
 MWWEASFjdAtfdrpt3fiEn72rXGlGeILEo5lmbvCyUY0lRm6Reo497kUt/uAbCfkd37xKHQG88b/
 hPuNPHGivQ/tqeleBmKipTkF3PgBqxMP8327ePttFEihJj+y4YUM+UGRJzCetS9zj3I77gHpvzM
 Wjp5jhvKX2ePUnkLtbsk+XY3yrsC7qHOazfXcmbCRWU9RY1bEPIqZtWAx7PrPyg3KxuLmJgwWQa
 SM89t3GZ3bXALBOJEICTlNXdS+wMwKu897o98fb2eGfDWuRqLp94gxJp5732gSfmDR2+ZrpfYns
 nLKfCwqojwDcuNQ==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

this follows what open gpu does.

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c b/drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c
index 11c50f31375f..f336f63cf2d4 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c
@@ -158,7 +158,8 @@ gh100_fsp_boot_gsp_fmc(struct nvkm_fsp *fsp, u64 args_addr, u32 rsvd_size, bool
 		NVDM_PAYLOAD_COT cot;
 	} msg = {};
 
-	msg.mctp_header = NVVAL(MCTP, HEADER, SOM, 1) |
+	msg.mctp_header = NVVAL(MCTP, HEADER, VERSION, 1) |
+			  NVVAL(MCTP, HEADER, SOM, 1) |
 			  NVVAL(MCTP, HEADER, EOM, 1) |
 			  NVVAL(MCTP, HEADER, SEID, 0) |
 			  NVVAL(MCTP, HEADER, SEQ, 0);

-- 
2.56.1

