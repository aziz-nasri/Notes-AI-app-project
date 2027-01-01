package main

import rego.v1

# Resources being created or changed (destroys are ignored).
changed contains rc if {
	some rc in input.resource_changes
	rc.change.after != null
}

deny contains msg if {
	some rc in changed
	rc.type == "aws_iam_role"
	not rc.change.after.permissions_boundary
	not rc.change.after_unknown.permissions_boundary
	msg := sprintf("%s: workload roles need the permissions boundary", [rc.address])
}

deny contains msg if {
	some rc in changed
	rc.type == "aws_nat_gateway"
	msg := sprintf("%s: NAT gateways break the no-egress rule (ADR-003)", [rc.address])
}

deny contains msg if {
	some rc in changed
	rc.type == "aws_route"
	rc.change.after.destination_cidr_block == "0.0.0.0/0"
	msg := sprintf("%s: default routes are not allowed (ADR-003)", [rc.address])
}

deny contains msg if {
	some rc in changed
	rc.type == "aws_vpc_security_group_ingress_rule"
	some field in ["cidr_ipv4", "cidr_ipv6"]
	rc.change.after[field] in {"0.0.0.0/0", "::/0"}
	msg := sprintf("%s: ingress open to the world", [rc.address])
}

# Note: a policy still unknown at plan time can't be checked here.
deny contains msg if {
	some rc in changed
	rc.type == "aws_iam_role_policy"
	policy := json.unmarshal(rc.change.after.policy)
	some statement in policy.Statement
	statement.Effect == "Allow"
	"*" in as_array(statement.Resource)
	some action in as_array(statement.Action)
	not session_manager(action)
	msg := sprintf("%s: %s must not use Resource \"*\"", [rc.address, action])
}

as_array(value) := value if is_array(value)

as_array(value) := [value] if is_string(value)

session_manager(action) if startswith(action, "ssmmessages:")

session_manager("ssm:UpdateInstanceInformation")
