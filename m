From: Dave Airlie <airlied@redhat.com>
Date: Mon, 07 Dec 2026 13:28:37 +1000
Subject: [PATCH 7/8] nouveau/nvkm: move mctp definitions to a shared file.
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-nouveau-cleanups-v1-7-8f214108993f@redhat.com>
References: <20261207-nouveau-cleanups-v1-0-8f214108993f@redhat.com>
In-Reply-To: <20261207-nouveau-cleanups-v1-0-8f214108993f@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3970; i=airlied@redhat.com;
 h=from:subject:message-id; bh=24puvclgA0QFmF7hOfgv3SaCP1m8W0pNP2jsLC7fj7A=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrFifmjTbVImpGPhZZLx+ziktNJsGpA9BntjacC
 bYDuuenX0qJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCaxYn5gAKCRAMdPNZecSG
 viH/D/9K9+/UYwWSMKThwKk5VJvEsHvRaKiIx7U3GNiKgY2UmpdAaR+ivwToHDKxhsgwptWopwb
 1j7Qm2MSBSYbJH9CGheQjU8OtH62zVI0mDqy7RMk3gLaGHnbKHzmEIy7LzXkYCKzTHF7MZPqRjQ
 RPQ6JzISGWoqrCa1h+hECDem5OTpHfPEUwXNZfZZp7Wk3BfSYpIMG+ruxhrKuzluDPaq1Ebq/k8
 sjVDGHrQjE5s9fRZ7QLGypakg/cit9s/q4+oPc8hAaF+wB226mylAT59IoieNcZXJEo0GNNeK7h
 OccYBnmdZ3RCB7e3hokywKACdH7k6LZ5dNsFHFDzvXZqpZ+xD07k0118nhAMDSBj44/Rm4XwEqM
 fWpsagtzN95AEZmiUFS3Hu8+hANycFEi98N/hI4st8zNtM8ULPZsaNvSU6Pd9WWFRUonD3GVbCg
 Xspil+nUtGNzKl2EqwB3xIgZMHWiUuOK1Lm7ekO0NuURONISxugRMAmb2C5B/ce0ESGnMJBcCwS
 v2e3giFkKamGlZHLk1Tvr8U63TsC4iWoKqpw4lNG3FMY1bMzEZp3KwDAaQM+diV0g7L6zT5cIYT
 jTT9Bsr1e1+Rmzj1RX3hr2ioTdm6sY6p04UOwRtadoycxeiTJAZu/shSP/pDwLosFMQDLldMgHT
 CdYidmkEGKkhRUw==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This is just a cleanup for using these later.

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/include/nvkm/core/mctp.h | 60 ++++++++++++++++++++++++
 drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c  | 55 +---------------------
 2 files changed, 61 insertions(+), 54 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/include/nvkm/core/mctp.h b/drivers/gpu/drm/nouveau/include/nvkm/core/mctp.h
new file mode 100644
index 000000000000..90c3262d516a
--- /dev/null
+++ b/drivers/gpu/drm/nouveau/include/nvkm/core/mctp.h
@@ -0,0 +1,60 @@
+/* SPDX-License-Identifier: MIT */
+#ifndef NVKM_MCTP_H
+#define NVKM_MCTP_H
+
+#define MCTP_HEADER_VERSION          3:0
+#define MCTP_HEADER_RSVD             7:4
+
+#define MCTP_HEADER_DEID            15:8
+#define MCTP_HEADER_SEID            23:16
+
+#define MCTP_HEADER_TAG             26:24
+#define MCTP_HEADER_TO              27:27
+#define MCTP_HEADER_SEQ             29:28
+#define MCTP_HEADER_EOM             30:30
+#define MCTP_HEADER_SOM             31:31
+
+#define MCTP_MSG_HEADER_TYPE         6:0
+#define MCTP_MSG_HEADER_IC           7:7
+
+#define MCTP_MSG_HEADER_VENDOR_ID   23:8
+#define MCTP_MSG_HEADER_NVDM_TYPE   31:24
+
+#define MCTP_MSG_HEADER_TYPE_VENDOR_PCI 0x7e
+#define MCTP_MSG_HEADER_VENDOR_ID_NV    0x10de
+
+#define NVDM_TYPE_COT                   0x14
+#define NVDM_TYPE_FSP_RESPONSE          0x15
+
+#pragma pack(1)
+typedef struct nvdm_payload_cot
+{
+    NvU16 version;
+    NvU16 size;
+    NvU64 gspFmcSysmemOffset;
+    NvU64 frtsSysmemOffset;
+    NvU32 frtsSysmemSize;
+
+    // Note this is an offset from the end of FB
+    NvU64 frtsVidmemOffset;
+    NvU32 frtsVidmemSize;
+
+    // Authentication related fields
+    NvU32 hash384[12];
+    NvU32 publicKey[96];
+    NvU32 signature[96];
+
+    NvU64 gspBootArgsSysmemOffset;
+} NVDM_PAYLOAD_COT;
+#pragma pack()
+
+#pragma pack(1)
+typedef struct
+{
+    NvU32 taskId;
+    NvU32 commandNvdmType;
+    NvU32 errorCode;
+} NVDM_PAYLOAD_COMMAND_RESPONSE;
+#pragma pack()
+
+#endif
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c b/drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c
index 2815be4bf5de..11c50f31375f 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c
@@ -10,60 +10,7 @@
 
 #include <nvrm/nvtypes.h>
 
-#define MCTP_HEADER_VERSION          3:0
-#define MCTP_HEADER_RSVD             7:4
-
-#define MCTP_HEADER_DEID            15:8
-#define MCTP_HEADER_SEID            23:16
-
-#define MCTP_HEADER_TAG             26:24
-#define MCTP_HEADER_TO              27:27
-#define MCTP_HEADER_SEQ             29:28
-#define MCTP_HEADER_EOM             30:30
-#define MCTP_HEADER_SOM             31:31
-
-#define MCTP_MSG_HEADER_TYPE         6:0
-#define MCTP_MSG_HEADER_IC           7:7
-
-#define MCTP_MSG_HEADER_VENDOR_ID   23:8
-#define MCTP_MSG_HEADER_NVDM_TYPE   31:24
-
-#define MCTP_MSG_HEADER_TYPE_VENDOR_PCI 0x7e
-#define MCTP_MSG_HEADER_VENDOR_ID_NV    0x10de
-
-#define NVDM_TYPE_COT                   0x14
-#define NVDM_TYPE_FSP_RESPONSE          0x15
-
-#pragma pack(1)
-typedef struct nvdm_payload_cot
-{
-    NvU16 version;
-    NvU16 size;
-    NvU64 gspFmcSysmemOffset;
-    NvU64 frtsSysmemOffset;
-    NvU32 frtsSysmemSize;
-
-    // Note this is an offset from the end of FB
-    NvU64 frtsVidmemOffset;
-    NvU32 frtsVidmemSize;
-
-    // Authentication related fields
-    NvU32 hash384[12];
-    NvU32 publicKey[96];
-    NvU32 signature[96];
-
-    NvU64 gspBootArgsSysmemOffset;
-} NVDM_PAYLOAD_COT;
-#pragma pack()
-
-#pragma pack(1)
-typedef struct
-{
-    NvU32 taskId;
-    NvU32 commandNvdmType;
-    NvU32 errorCode;
-} NVDM_PAYLOAD_COMMAND_RESPONSE;
-#pragma pack()
+#include <nvkm/core/mctp.h>
 
 static u32
 gh100_fsp_poll(struct nvkm_fsp *fsp)

-- 
2.56.1

