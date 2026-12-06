// © Broadcom. All Rights Reserved.
// The term "Broadcom" refers to Broadcom Inc. and/or its subsidiaries.
// SPDX-License-Identifier: Apache-2.0

package v1alpha1

import (
	metav1 "k8s.io/apimachinery/pkg/apis/meta/v1"
)

// KubeVirtMachineTemplateResourceMetadata is the metadata stamped onto each
// KubeVirtMachine created from a template.
type KubeVirtMachineTemplateResourceMetadata struct {
	// +optional
	Labels map[string]string `json:"labels,omitempty"`

	// +optional
	Annotations map[string]string `json:"annotations,omitempty"`
}

// KubeVirtMachineTemplateResource is the KubeVirtMachine each stamped machine
// gets.
type KubeVirtMachineTemplateResource struct {
	// +optional
	Metadata KubeVirtMachineTemplateResourceMetadata `json:"metadata,omitempty"`

	// Spec is copied verbatim into each stamped KubeVirtMachine. Fields that
	// must differ between machines, such as a fixed MAC address, are refused.
	//
	// +kubebuilder:validation:XValidation:rule="!has(self.interfaces) || self.interfaces.all(i, !has(i.macAddress))",message="interfaces[].macAddress must be empty in a template: every stamped machine would get the same MAC"
	// +required
	Spec KubeVirtMachineSpec `json:"spec"`
}

// KubeVirtMachineTemplateSpec is the desired state of a template.
type KubeVirtMachineTemplateSpec struct {
	// +required
	Template KubeVirtMachineTemplateResource `json:"template"`
}

// +kubebuilder:object:root=true
// +kubebuilder:resource:scope=Namespaced,shortName=kvmt,categories=vm-api
// +kubebuilder:metadata:labels="vm-api.io/v1alpha1=v1alpha1"
// +kubebuilder:metadata:labels="vm-api.io/provider-template=true"
// +kubebuilder:printcolumn:name="Age",type=date,JSONPath=`.metadata.creationTimestamp`

// KubeVirtMachineTemplate is the KubeVirt half of a warm pool's machines: a
// VirtualMachineWarmPool's template.spec.infrastructureRef names one, and
// every member's KubeVirtMachine is stamped from it (vm-api spec 004 FR-6.1).
// Its spec is immutable, so a pool's members never drift from the template
// the pool's hash records; create a new template and point the pool at it
// instead.
type KubeVirtMachineTemplate struct {
	metav1.TypeMeta   `json:",inline"`
	metav1.ObjectMeta `json:"metadata,omitempty"`

	// +kubebuilder:validation:XValidation:rule="self == oldSelf",message="a KubeVirtMachineTemplate spec is immutable; create a new template instead"
	// +required
	Spec KubeVirtMachineTemplateSpec `json:"spec"`
}

// +kubebuilder:object:root=true

// KubeVirtMachineTemplateList is a list of KubeVirtMachineTemplate objects.
type KubeVirtMachineTemplateList struct {
	metav1.TypeMeta `json:",inline"`
	metav1.ListMeta `json:"metadata,omitempty"`
	Items           []KubeVirtMachineTemplate `json:"items"`
}
