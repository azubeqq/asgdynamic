# Информация о тестовой ASG
output "test_asg_name" {
  description = "Name of test Auto Scaling Group"
  value       = aws_autoscaling_group.test_asg.name
}

output "test_asg_desired_capacity" {
  description = "Desired capacity of test ASG"
  value       = aws_autoscaling_group.test_asg.desired_capacity
}

# Получить IP инстансов можно через AWS CLI или dynamic inventory
output "test_asg_info" {
  value = "Use dynamic inventory to find instance IPs: ansible-inventory -i inventory/aws_ec2.yml --graph"
}
