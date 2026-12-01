From: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
Date: Tue, 01 Dec 2026 08:30:11 +0000
Subject: [PATCH 2/2] KVM: arm64: selftests: Test redistributor region
 indices above 255
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-vgic-rdist-index-v1-2-1a2264239600@gmail.com>
References: <20261201-vgic-rdist-index-v1-0-1a2264239600@gmail.com>
In-Reply-To: <20261201-vgic-rdist-index-v1-0-1a2264239600@gmail.com>
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>, 
 Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, Eric Auger <eric.auger@redhat.com>, 
 Christoffer Dall <christoffer.dall@arm.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, 
 Sean Christopherson <seanjc@google.com>, Shuah Khan <shuah@kernel.org>
Cc: linux-arm-kernel@lists.infradead.org, kvmarm@lists.linux.dev, 
 linux-kernel@vger.kernel.org, kvm@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, 
 Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796113813; l=2104;
 i=raffaele.tranfaglia@gmail.com; s=20261011; h=from:subject:message-id;
 bh=be5TfSDZpCG7mo6o9M/ZFcgh3pZYxjgqFpaD4tyos18=;
 b=mRD2NOdvGGo0GEIoV5ogmRZeAG2QRY90F06IylhY2+gtD1mfC5TLV9e+Ld20ryXxDCN6Zxn1S
 B8UWsiAV/MjA0ZOsAUw4kZ/jYCciNk2FWfzOVLi3JHOyYb3msEnr6Yi
X-Developer-Key: i=raffaele.tranfaglia@gmail.com; a=ed25519;
 pk=mweuSGNM6vguCTdqa+aiHwMXdgk70suj2wolzCp6XGM=
X-Endpoint-Received: by B4 Relay for raffaele.tranfaglia@gmail.com/20261011 with auth_id=1160
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Check that KVM_VGIC_V3_ADDR_TYPE_REDIST_REGION uses the whole 12-bit
index field: registering the first region with index 256 must fail with
-EINVAL, and reading the characteristics of the non-existent region 256
must fail with -ENOENT. Before the fix, index 256 aliased index 0 in
both cases.

Signed-off-by: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
---
 tools/testing/selftests/kvm/arm64/vgic_init.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/tools/testing/selftests/kvm/arm64/vgic_init.c b/tools/testing/selftests/kvm/arm64/vgic_init.c
index 5a30f3cb039b..5752ddedbaf8 100644
--- a/tools/testing/selftests/kvm/arm64/vgic_init.c
+++ b/tools/testing/selftests/kvm/arm64/vgic_init.c
@@ -274,6 +274,13 @@ static void subtest_v3_redist_regions(struct vm_gic *v)
 	TEST_ASSERT(ret && errno == EINVAL,
 		    "attempt to register the first rdist region with index != 0");
 
+	/* The index field is 12 bits wide: 256 must not alias index 0. */
+	addr = REDIST_REGION_ATTR_ADDR(2, 0x200000, 0, 256);
+	ret = __kvm_device_attr_set(v->gic_fd, KVM_DEV_ARM_VGIC_GRP_ADDR,
+				    KVM_VGIC_V3_ADDR_TYPE_REDIST_REGION, &addr);
+	TEST_ASSERT(ret && errno == EINVAL,
+		    "attempt to register the first rdist region with index 256");
+
 	addr = REDIST_REGION_ATTR_ADDR(2, 0x201000, 0, 1);
 	ret = __kvm_device_attr_set(v->gic_fd, KVM_DEV_ARM_VGIC_GRP_ADDR,
 				    KVM_VGIC_V3_ADDR_TYPE_REDIST_REGION, &addr);
@@ -346,6 +353,12 @@ static void subtest_v3_redist_regions(struct vm_gic *v)
 				    KVM_VGIC_V3_ADDR_TYPE_REDIST_REGION, &addr);
 	TEST_ASSERT(ret && errno == ENOENT, "read characteristics of non existing region");
 
+	addr = REDIST_REGION_ATTR_ADDR(0, 0, 0, 256);
+	ret = __kvm_device_attr_get(v->gic_fd, KVM_DEV_ARM_VGIC_GRP_ADDR,
+				    KVM_VGIC_V3_ADDR_TYPE_REDIST_REGION, &addr);
+	TEST_ASSERT(ret && errno == ENOENT,
+		    "read characteristics of non existing region #256");
+
 	addr = 0x260000;
 	kvm_device_attr_set(v->gic_fd, KVM_DEV_ARM_VGIC_GRP_ADDR,
 			    KVM_VGIC_V3_ADDR_TYPE_DIST, &addr);

-- 
2.56.0

