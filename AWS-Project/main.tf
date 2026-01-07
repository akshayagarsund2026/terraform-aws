# Define the AWS provider configuration.
provider "aws" {
  region = "eu-west-1"  #AWS region.
}

variable "cidr" {
  default = "10.0.0.0/16"
}

resource "aws_key_pair" "mykeypair" {
  key_name   = "terraform-aksh"  # SSH key name
  public_key = file("~/.ssh/id_rsa.pub")  # Path to your public key file
}

resource "aws_vpc" "mytestvpc" {
  cidr_block = var.cidr
}

resource "aws_subnet" "testsubnet1" {
  vpc_id                  = aws_vpc.mytestvpc.id
  cidr_block              = "10.0.0.0/24"
  availability_zone       = "eu-west-1a"
  map_public_ip_on_launch = true
}

resource "aws_subnet" "testsubnet2" {
  vpc_id                  = aws_vpc.mytestvpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "eu-west-1b"
  map_public_ip_on_launch = true
}

resource "aws_internet_gateway" "testigw" {
  vpc_id = aws_vpc.mytestvpc.id
}

resource "aws_route_table" "testRT" {
  vpc_id = aws_vpc.mytestvpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.testigw.id
  }
}

resource "aws_route_table_association" "rta1" {
  subnet_id      = aws_subnet.testsubnet1.id
  route_table_id = aws_route_table.testRT.id
}

resource "aws_security_group" "webSg" {
  name   = "web"
  vpc_id = aws_vpc.mytestvpc.id

  ingress {
    description = "HTTP allow VPC"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "Web-sg"
  }
}

resource "aws_instance" "server" {
  ami                    = "ami-049442a6cf8319180"
  instance_type          = "t3.micro"
  key_name      = aws_key_pair.mykeypair.key_name
  vpc_security_group_ids = [aws_security_group.webSg.id]
  subnet_id              = aws_subnet.testsubnet1.id

  connection {
    type        = "ssh"
    user        = "ubuntu"  # username for your EC2 instance
    private_key = file("~/.ssh/id_rsa")  # private key
    host        = self.public_ip
  }

  # File provisioner to copy a file from local to the remote EC2 instance
  provisioner "file" {
    source      = "app.py"  # Path to your local file
    destination = "/home/ubuntu/app.py"  # path on the remote instance
  }

  provisioner "remote-exec" {
    inline = [
      "echo 'Hello from the remote instance'",
      "sudo apt update -y",  # Update package lists (for ubuntu)
      "sudo apt-get install -y python3-pip",  #package installation
      "cd /home/ubuntu",
      "sudo pip3 install flask",
      "sudo python3 app.py &",
    ]
  }
}

