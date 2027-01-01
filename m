From: Chenrui Zhang <zzhou5797@gmail.com>
Date: Fri, 01 Jan 2027 22:46:01 +0100
Subject: [PATCH 1/2] KVM: nVMX: Expose Pause-Loop Exiting to L1 hypervisors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270101-s2-send-v1-1-2622d92a7641@gmail.com>
References: <20270101-s2-send-v1-0-2622d92a7641@gmail.com>
In-Reply-To: <20270101-s2-send-v1-0-2622d92a7641@gmail.com>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, Thomas Gleixner <tglx@kernel.org>, 
 Ingo Molnar <mingo@redhat.com>, Borislav Petkov <bp@alien8.de>, 
 Dave Hansen <dave.hansen@linux.intel.com>, x86@kernel.org, 
 "H. Peter Anvin" <hpa@zytor.com>, Shuah Khan <shuah@kernel.org>
Cc: kvm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-kselftest@vger.kernel.org, Chenrui Zhang <zzhou5797@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798839960; l=5862;
 i=zzhou5797@gmail.com; h=from:subject:message-id;
 bh=34muJMqFGvt2X02Rl06gSJSSbp9CrkcKg3wPOvG0q88=;
 b=zxbZXx+K6D3r8mwQtacBInW42HtTqtW2YOJ2y2UnrRHnUyJJfHZWeVnUd6A4nBRbXuX1Fovwz
 qxITjUfIpM/A/fzYhfnxgbvZ1s12ySYew1ZJ7tPdNKUfqeEEjmm9Uf2
X-Developer-Key: i=zzhou5797@gmail.com; a=ed25519;
 pk=lYObAy4s7Qrka8qQxVL+lip89k4vbt2ppKqA+L3XZYg=
X-Endpoint-Received: by B4 Relay for zzhou5797@gmail.com/default with auth_id=2022
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Expose SECONDARY_EXEC_PAUSE_LOOP_EXITING and the PLE_GAP / PLE_WINDOW
vmcs12 fields to L1 hypervisors when hardware PLE is available, so that
L1 hypervisors (e.g. KVM, or any hypervisor not using eVMCS) can detect
and yield spinning L2 vCPUs under overcommit.

Place ple_gap and ple_window in existing padding32 slots of struct
vmcs12 (offsets 932 and 936) so that the structure layout, and thus the
nested state ABI, remains unchanged, and gate both fields in
cpu_has_vmcs12_field() on cpu_has_vmx_ple() so that KVM doesn't
advertise or accept them on CPUs without PLE.  The fields' VMCS
indices (0x10 and 0x11) are below KVM's existing maximum, i.e.
MSR_IA32_VMX_VMCS_ENUM is unaffected.

Take SECONDARY_EXEC_PAUSE_LOOP_EXITING solely from vmcs12 and write
PLE_GAP / PLE_WINDOW to vmcs02 only when L1 enables PLE.  Note, this
changes behavior for L2 when L1 does NOT enable PLE.  Previously,
vmcs02 inherited the PLE control from vmcs01, but KVM never initialized
PLE_GAP in vmcs02, i.e. ran L2 with PLE enabled and PLE_GAP=0.  With a
zero gap, every PAUSE is considered the start of a new loop, so L0's
PLE never generated VM-Exits for L2 and no L0 PLE VM-Exits are lost by
this change.  However, simply having the PLE control enabled can affect
PAUSE latency: on an i9-13950HX, 50M PAUSE iterations took ~880ms in L2
with the PLE control enabled (PLE_GAP=0) versus ~3040ms with it
disabled, the latter matching bare metal.  With this change, PAUSE in
such L2 guests executes with its native latency, as it would without
nested virtualization.

Restrict the vmx->ple_window_dirty writeback in vmx_vcpu_run() to
!is_guest_mode() so that L0's adaptive window updates neither clobber
L1's PLE_WINDOW in vmcs02 nor get consumed while running vmcs02 and
thus lost for vmcs01.

Signed-off-by: Chenrui Zhang <zzhou5797@gmail.com>
---
 arch/x86/kvm/vmx/nested.c | 7 +++++++
 arch/x86/kvm/vmx/vmcs12.c | 5 +++++
 arch/x86/kvm/vmx/vmcs12.h | 6 +++++-
 arch/x86/kvm/vmx/vmx.c    | 2 +-
 4 files changed, 18 insertions(+), 2 deletions(-)

diff --git a/arch/x86/kvm/vmx/nested.c b/arch/x86/kvm/vmx/nested.c
index d0e09d59c..9187f92a3 100644
--- a/arch/x86/kvm/vmx/nested.c
+++ b/arch/x86/kvm/vmx/nested.c
@@ -2457,6 +2457,7 @@ static void prepare_vmcs02_early(struct vcpu_vmx *vmx, struct loaded_vmcs *vmcs0
 				  SECONDARY_EXEC_ENABLE_RDTSCP |
 				  SECONDARY_EXEC_ENABLE_XSAVES |
 				  SECONDARY_EXEC_ENABLE_USR_WAIT_PAUSE |
+				  SECONDARY_EXEC_PAUSE_LOOP_EXITING |
 				  SECONDARY_EXEC_VIRTUAL_INTR_DELIVERY |
 				  SECONDARY_EXEC_APIC_REGISTER_VIRT |
 				  SECONDARY_EXEC_ENABLE_VMFUNC |
@@ -2473,6 +2474,11 @@ static void prepare_vmcs02_early(struct vcpu_vmx *vmx, struct loaded_vmcs *vmcs0
 		/* VMCS shadowing for L2 is emulated for now */
 		exec_control &= ~SECONDARY_EXEC_SHADOW_VMCS;
 
+		if (exec_control & SECONDARY_EXEC_PAUSE_LOOP_EXITING) {
+			vmcs_write32(PLE_GAP, vmcs12->ple_gap);
+			vmcs_write32(PLE_WINDOW, vmcs12->ple_window);
+		}
+
 		/*
 		 * Preset *DT exiting when emulating UMIP, so that vmx_set_cr4()
 		 * will not have to rewrite the controls just for this bit.
@@ -7205,6 +7211,7 @@ static void nested_vmx_setup_secondary_ctls(u32 ept_caps,
 		SECONDARY_EXEC_RDRAND_EXITING |
 		SECONDARY_EXEC_ENABLE_INVPCID |
 		SECONDARY_EXEC_ENABLE_VMFUNC |
+		SECONDARY_EXEC_PAUSE_LOOP_EXITING |
 		SECONDARY_EXEC_RDSEED_EXITING |
 		SECONDARY_EXEC_ENABLE_XSAVES |
 		SECONDARY_EXEC_TSC_SCALING |
diff --git a/arch/x86/kvm/vmx/vmcs12.c b/arch/x86/kvm/vmx/vmcs12.c
index 1ebe67c38..0b6b51929 100644
--- a/arch/x86/kvm/vmx/vmcs12.c
+++ b/arch/x86/kvm/vmx/vmcs12.c
@@ -82,6 +82,8 @@ static const u16 kvm_supported_vmcs12_field_offsets[] __initconst = {
 	FIELD(VM_ENTRY_INSTRUCTION_LEN, vm_entry_instruction_len),
 	FIELD(TPR_THRESHOLD, tpr_threshold),
 	FIELD(SECONDARY_VM_EXEC_CONTROL, secondary_vm_exec_control),
+	FIELD(PLE_GAP, ple_gap),
+	FIELD(PLE_WINDOW, ple_window),
 	FIELD(VM_INSTRUCTION_ERROR, vm_instruction_error),
 	FIELD(VM_EXIT_REASON, vm_exit_reason),
 	FIELD(VM_EXIT_INTR_INFO, vm_exit_intr_info),
@@ -196,6 +198,9 @@ static __init bool cpu_has_vmcs12_field(unsigned int idx)
 		return cpu_has_load_perf_global_ctrl();
 	case SECONDARY_VM_EXEC_CONTROL:
 		return cpu_has_secondary_exec_ctrls();
+	case PLE_GAP:
+	case PLE_WINDOW:
+		return cpu_has_vmx_ple();
 	case GUEST_S_CET:
 	case GUEST_SSP:
 	case GUEST_INTR_SSP_TABLE:
diff --git a/arch/x86/kvm/vmx/vmcs12.h b/arch/x86/kvm/vmx/vmcs12.h
index 21cd1b75e..62b8fcc7b 100644
--- a/arch/x86/kvm/vmx/vmcs12.h
+++ b/arch/x86/kvm/vmx/vmcs12.h
@@ -171,7 +171,9 @@ struct __packed vmcs12 {
 	u32 guest_sysenter_cs;
 	u32 host_ia32_sysenter_cs;
 	u32 vmx_preemption_timer_value;
-	u32 padding32[7]; /* room for future expansion */
+	u32 ple_gap;
+	u32 ple_window;
+	u32 padding32[5]; /* room for future expansion */
 	u16 virtual_processor_id;
 	u16 posted_intr_nv;
 	u16 guest_es_selector;
@@ -353,6 +355,8 @@ static inline void vmx_check_vmcs12_offsets(void)
 	CHECK_OFFSET(guest_sysenter_cs, 920);
 	CHECK_OFFSET(host_ia32_sysenter_cs, 924);
 	CHECK_OFFSET(vmx_preemption_timer_value, 928);
+	CHECK_OFFSET(ple_gap, 932);
+	CHECK_OFFSET(ple_window, 936);
 	CHECK_OFFSET(virtual_processor_id, 960);
 	CHECK_OFFSET(posted_intr_nv, 962);
 	CHECK_OFFSET(guest_es_selector, 964);
diff --git a/arch/x86/kvm/vmx/vmx.c b/arch/x86/kvm/vmx/vmx.c
index 47608d6f0..b1ef60aa1 100644
--- a/arch/x86/kvm/vmx/vmx.c
+++ b/arch/x86/kvm/vmx/vmx.c
@@ -7387,7 +7387,7 @@ fastpath_t vmx_vcpu_run(struct kvm_vcpu *vcpu, u64 run_flags)
 
 	trace_kvm_entry(vcpu, force_immediate_exit);
 
-	if (vmx->ple_window_dirty) {
+	if (vmx->ple_window_dirty && !is_guest_mode(vcpu)) {
 		vmx->ple_window_dirty = false;
 		vmcs_write32(PLE_WINDOW, vmx->ple_window);
 	}

-- 
2.56.1

