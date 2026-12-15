From: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
Date: Tue, 15 Dec 2026 17:28:39 +0100
Subject: [PATCH 2/2] KVM: arm64: selftests: Test ITS base address retry
 after a full MMIO bus
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-vgic-its-iodev-rollback-v1-2-ebc0e005e306@gmail.com>
References: <20261215-vgic-its-iodev-rollback-v1-0-ebc0e005e306@gmail.com>
In-Reply-To: <20261215-vgic-its-iodev-rollback-v1-0-ebc0e005e306@gmail.com>
To: Marc Zyngier <maz@kernel.org>, Oliver Upton <oupton@kernel.org>, 
 Fuad Tabba <fuad.tabba@linux.dev>, Joey Gouly <joey.gouly@arm.com>, 
 Steffen Eiden <seiden@linux.ibm.com>, 
 Suzuki K Poulose <suzuki.poulose@arm.com>, 
 Zenghui Yu <yuzenghui@huawei.com>, 
 Catalin Marinas <catalin.marinas@arm.com>, Will Deacon <will@kernel.org>, 
 Mark Rutland <mark.rutland@arm.com>, Eric Auger <eric.auger@redhat.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, 
 Sean Christopherson <seanjc@google.com>, Shuah Khan <shuah@kernel.org>
Cc: linux-arm-kernel@lists.infradead.org, kvmarm@lists.linux.dev, 
 kvm@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797352119; l=3367;
 i=raffaele.tranfaglia@gmail.com; s=20261011; h=from:subject:message-id;
 bh=jH/crbrJaGVBYjOL7MssB7ASUxn8xeolNbo1r21XXjg=;
 b=YjjV7u9gTE0V5Devg/xgW9EojPl9W7wrghk+ZfvwJmhY21fmh9nM8S2hOPQBJs0u+GNwuHaZS
 eqv3kWEEQVkDx37a00ComrDwEjHmhUOMHj9rtt0WUFaibOtsofeynWc
X-Developer-Key: i=raffaele.tranfaglia@gmail.com; a=ed25519;
 pk=mweuSGNM6vguCTdqa+aiHwMXdgk70suj2wolzCp6XGM=
X-Endpoint-Received: by B4 Relay for raffaele.tranfaglia@gmail.com/20261011 with auth_id=1160
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fill the MMIO bus with coalesced MMIO zones, which count towards its
device limit, so that setting the ITS base address fails with -ENOSPC.
Check that the failed address is not kept, then free one zone and check
that the base address can be set.

Without the fix, the address read back after the failure is the one
that could not be registered.

Signed-off-by: Raffaele Tranfaglia <raffaele.tranfaglia@gmail.com>
---
 tools/testing/selftests/kvm/arm64/vgic_init.c | 68 +++++++++++++++++++++++++++
 1 file changed, 68 insertions(+)

diff --git a/tools/testing/selftests/kvm/arm64/vgic_init.c b/tools/testing/selftests/kvm/arm64/vgic_init.c
index 5a30f3cb039b..9db51d6c870a 100644
--- a/tools/testing/selftests/kvm/arm64/vgic_init.c
+++ b/tools/testing/selftests/kvm/arm64/vgic_init.c
@@ -774,6 +774,73 @@ static void test_v3_its_region(void)
 	vm_gic_destroy(&v);
 }
 
+#define ITS_RETRY_BASE		0x400000
+#define ITS_RETRY_ZONES_BASE	0x10000000
+#define ITS_RETRY_ZONE_SIZE	8
+#define ITS_RETRY_MAX_ZONES	2000
+
+static int its_retry_add_zone(struct kvm_vm *vm, int i)
+{
+	struct kvm_coalesced_mmio_zone zone = {
+		.addr = ITS_RETRY_ZONES_BASE + i * ITS_RETRY_ZONE_SIZE,
+		.size = ITS_RETRY_ZONE_SIZE,
+	};
+
+	return __vm_ioctl(vm, KVM_REGISTER_COALESCED_MMIO, &zone);
+}
+
+/*
+ * Coalesced MMIO zones count towards the limit of devices on the MMIO bus.
+ * Fill the bus with them so that registering the ITS frame fails, then free
+ * one zone and check that the ITS base address can be set.
+ */
+static void test_v3_its_region_retry(void)
+{
+	struct kvm_vcpu *vcpus[NR_VCPUS];
+	struct vm_gic v;
+	int its_fd, ret, i;
+	u64 addr;
+
+	v = vm_gic_create_with_vcpus(KVM_DEV_TYPE_ARM_VGIC_V3, NR_VCPUS,
+				     guest_code, vcpus);
+	its_fd = kvm_create_device(v.vm, KVM_DEV_TYPE_ARM_VGIC_ITS);
+
+	for (i = 0; i < ITS_RETRY_MAX_ZONES; i++) {
+		ret = its_retry_add_zone(v.vm, i);
+		if (ret)
+			break;
+	}
+	TEST_ASSERT(i && ret && errno == ENOSPC,
+		    "fill the MMIO bus with coalesced MMIO zones");
+
+	addr = ITS_RETRY_BASE;
+	ret = __kvm_device_attr_set(its_fd, KVM_DEV_ARM_VGIC_GRP_ADDR,
+				    KVM_VGIC_ITS_ADDR_TYPE, &addr);
+	TEST_ASSERT(ret && errno == ENOSPC,
+		    "register ITS region on a full MMIO bus");
+
+	kvm_device_attr_get(its_fd, KVM_DEV_ARM_VGIC_GRP_ADDR,
+			    KVM_VGIC_ITS_ADDR_TYPE, &addr);
+	TEST_ASSERT(addr != ITS_RETRY_BASE,
+		    "ITS base kept after a failed registration");
+
+	kvm_vm_unregister_coalesced_io(v.vm, ITS_RETRY_ZONES_BASE,
+				       ITS_RETRY_ZONE_SIZE, false);
+
+	addr = ITS_RETRY_BASE;
+	ret = __kvm_device_attr_set(its_fd, KVM_DEV_ARM_VGIC_GRP_ADDR,
+				    KVM_VGIC_ITS_ADDR_TYPE, &addr);
+	TEST_ASSERT(!ret, "retry ITS region after freeing a zone, errno = %d",
+		    errno);
+
+	kvm_device_attr_get(its_fd, KVM_DEV_ARM_VGIC_GRP_ADDR,
+			    KVM_VGIC_ITS_ADDR_TYPE, &addr);
+	TEST_ASSERT_EQ(addr, ITS_RETRY_BASE);
+
+	close(its_fd);
+	vm_gic_destroy(&v);
+}
+
 static void test_v3_nassgicap(void)
 {
 	struct kvm_vcpu *vcpus[NR_VCPUS];
@@ -1083,6 +1150,7 @@ void run_tests(u32 gic_dev_type)
 		test_v3_last_bit_single_rdist();
 		test_v3_redist_ipa_range_check_at_vcpu_run();
 		test_v3_its_region();
+		test_v3_its_region_retry();
 		test_v3_sysregs();
 		test_v3_nassgicap();
 	}

-- 
2.56.0

