#!/usr/bin/env python3
"""
Generate detailed workflow diagram for ORAS PoC showing complete sequence
"""

from diagrams import Diagram, Cluster, Edge
from diagrams.custom import Custom
from diagrams.onprem.container import Docker
from diagrams.onprem.client import User
from diagrams.programming.language import Bash
from diagrams.generic.storage import Storage
from diagrams.generic.compute import Rack
from diagrams.generic.blank import Blank
import os

# Set output directory
output_dir = os.path.dirname(os.path.abspath(__file__))

# Graph attributes for vertical layout
graph_attr = {
    "fontsize": "16",
    "bgcolor": "white",
    "pad": "0.5",
    "splines": "ortho",
    "nodesep": "0.6",
    "ranksep": "1.5"
}

node_attr = {
    "fontsize": "11",
    "height": "1.0",
    "width": "2.0"
}

edge_attr = {
    "fontsize": "10"
}

with Diagram(
    "ORAS PoC - Complete Workflow Sequence",
    filename=os.path.join(output_dir, "oras_workflow"),
    show=False,
    direction="TB",
    graph_attr=graph_attr,
    node_attr=node_attr,
    edge_attr=edge_attr,
    outformat="png"
):

    # Phase 1: Setup
    with Cluster("Phase 1: Setup (One-Time)"):
        setup_start = User("Developer")

        with Cluster("Setup Steps"):
            install = Bash("install-oras.sh")
            start_reg = Bash("start-registry.sh")
            verify = Bash("verify-setup.sh")

        registry_ready = Docker("Zot Registry\nRunning")
        oras_ready = Bash("ORAS CLI\nInstalled")

    # Phase 2: Content Creation
    with Cluster("Phase 2: Producer - Content Creation"):
        producer = User("Content Producer")

        with Cluster("Creation Workflow"):
            publish_cmd = Bash("publish.sh\n--version v1.0.0\n--set-latest")
            create_step = Bash("create-content.sh")
            template_read = Storage("Template\n+ Variables")
            staging_write = Storage("Staging\nv1.0.0.json")

    # Phase 3: Artifact Push
    with Cluster("Phase 3: Producer - Push to Registry"):
        with Cluster("Push Workflow"):
            push_step = Bash("push-artifact.sh")
            oras_push = Bash("ORAS CLI\nPush Operation")
            registry_store = Docker("Registry Storage")
            artifact_stored = Storage("OCI Artifact\nv1.0.0\n+ latest tag")

    # Phase 4: Consumer Monitoring
    with Cluster("Phase 4: Consumer - Monitoring Setup"):
        consumer = User("Content Consumer")

        with Cluster("Daemon Start"):
            daemon_start = Bash("daemon.sh start")
            daemon_process = Bash("Background\nDaemon Process")
            monitor_loop = Bash("monitor.sh\n(Poll every 30s)")

    # Phase 5: Version Detection
    with Cluster("Phase 5: Consumer - Version Detection"):
        with Cluster("Detection Flow"):
            query_tags = Bash("Query Registry\nTags")
            compare_versions = Bash("Compare with\nState File")
            state_file = Storage("last-version.txt")
            detect_new = Bash("New Version\nDetected!")

    # Phase 6: Auto-Pull
    with Cluster("Phase 6: Consumer - Auto-Pull Content"):
        with Cluster("Pull Workflow"):
            pull_cmd = Bash("pull-artifact.sh\n--version v1.0.0")
            oras_pull = Bash("ORAS CLI\nPull Operation")
            download_artifact = Storage("Downloaded\nArtifact")
            update_state = Storage("Update State\nto v1.0.0")

    # Phase 7: Application Usage
    with Cluster("Phase 7: Application - Content Usage"):
        app_read = Rack("Application\nReads Content")
        content_used = Storage("JSON Content\nLoaded")
        business_logic = Rack("Business Logic\nApplied")

    # Phase 8: Update Cycle
    with Cluster("Phase 8: Update Cycle (New Version)"):
        producer2 = User("Producer\nPublishes v1.1.0")
        daemon_detects = Bash("Daemon Detects\nv1.1.0")
        auto_pull = Bash("Auto-Pull\nv1.1.0")
        app_update = Rack("App Uses\nv1.1.0")

    # Connect Phase 1
    setup_start >> Edge(label="1") >> install
    install >> Edge(label="2") >> start_reg
    start_reg >> Edge(label="3") >> verify
    verify >> Edge(label="4a") >> registry_ready
    verify >> Edge(label="4b") >> oras_ready

    # Connect Phase 2
    producer >> Edge(label="5", color="blue", style="bold") >> publish_cmd
    publish_cmd >> Edge(label="6") >> create_step
    create_step >> Edge(label="7") >> template_read
    template_read >> Edge(label="8") >> staging_write

    # Connect Phase 3
    staging_write >> Edge(label="9", color="blue", style="bold") >> push_step
    push_step >> Edge(label="10") >> oras_push
    oras_push >> Edge(label="11", color="blue", style="bold") >> registry_store
    registry_store >> Edge(label="12") >> artifact_stored

    # Connect Phase 4
    consumer >> Edge(label="13", color="green", style="bold") >> daemon_start
    daemon_start >> Edge(label="14") >> daemon_process
    daemon_process >> Edge(label="15") >> monitor_loop

    # Connect Phase 5
    monitor_loop >> Edge(label="16", color="green") >> query_tags
    query_tags >> Edge(label="17") >> compare_versions
    compare_versions >> Edge(label="18") >> state_file
    compare_versions >> Edge(label="19", color="orange", style="bold") >> detect_new

    # Connect Phase 6
    detect_new >> Edge(label="20", color="orange", style="bold") >> pull_cmd
    pull_cmd >> Edge(label="21") >> oras_pull
    oras_pull >> Edge(label="22", color="orange", style="bold") >> download_artifact
    download_artifact >> Edge(label="23") >> update_state

    # Connect Phase 7
    download_artifact >> Edge(label="24", color="purple", style="bold") >> app_read
    app_read >> Edge(label="25") >> content_used
    content_used >> Edge(label="26") >> business_logic

    # Connect Phase 8 (cycle back)
    business_logic >> Edge(label="27", style="dashed") >> producer2
    producer2 >> Edge(label="28", color="blue") >> daemon_detects
    daemon_detects >> Edge(label="29", color="orange") >> auto_pull
    auto_pull >> Edge(label="30", color="purple") >> app_update

print("✓ Workflow diagram generated: docs/oras_workflow.png")
