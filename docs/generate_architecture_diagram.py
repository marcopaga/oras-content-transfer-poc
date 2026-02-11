#!/usr/bin/env python3
"""
Generate architecture diagram for ORAS-based JSON Content Transfer PoC
"""

from diagrams import Diagram, Cluster, Edge
from diagrams.custom import Custom
from diagrams.onprem.container import Docker
from diagrams.onprem.client import User
from diagrams.programming.language import Bash
from diagrams.generic.storage import Storage
from diagrams.generic.compute import Rack
from diagrams.onprem.database import PostgreSQL
import os

# Set output directory
output_dir = os.path.dirname(os.path.abspath(__file__))

# Graph attributes for better layout
graph_attr = {
    "fontsize": "16",
    "bgcolor": "white",
    "pad": "0.5",
    "splines": "ortho",
    "nodesep": "0.8",
    "ranksep": "1.2"
}

node_attr = {
    "fontsize": "12",
    "height": "1.2",
    "width": "1.5"
}

edge_attr = {
    "fontsize": "11"
}

with Diagram(
    "ORAS Content Transfer Architecture",
    filename=os.path.join(output_dir, "oras_architecture"),
    show=False,
    direction="LR",
    graph_attr=graph_attr,
    node_attr=node_attr,
    edge_attr=edge_attr,
    outformat="png"
):

    # Producer Cluster
    with Cluster("Producer\n(Content Creation & Publishing)"):
        producer_user = User("Content\nCreator")

        with Cluster("Producer Scripts"):
            create_content = Bash("create-content.sh\n(Generate JSON)")
            push_artifact = Bash("push-artifact.sh\n(ORAS Push)")
            publish = Bash("publish.sh\n(Orchestrator)")

        with Cluster("Producer Data"):
            template = Storage("Template\n(JSON)")
            staging = Storage("Staging\nDirectory")

    # Registry Cluster
    with Cluster("OCI Registry\n(localhost:5001)"):
        registry = Docker("Zot Registry\n(Container)")

        with Cluster("Registry Storage"):
            artifacts = Storage("OCI Artifacts\n(Versioned)")
            manifest = Storage("Manifests &\nAnnotations")

    # Consumer Cluster
    with Cluster("Consumer\n(Monitoring & Retrieval)"):

        with Cluster("Consumer Scripts"):
            monitor = Bash("monitor.sh\n(Version Check)")
            pull_artifact = Bash("pull-artifact.sh\n(ORAS Pull)")
            daemon = Bash("daemon.sh\n(Continuous\nMonitor)")

        with Cluster("Consumer Data"):
            artifacts_dir = Storage("Downloaded\nArtifacts")
            state = Storage("State File\n(last-version.txt)")
            logs = Storage("Daemon\nLogs")

        consumer_app = Rack("Application\n(Uses Content)")

    # ORAS CLI (shared component)
    with Cluster("ORAS CLI\n(Project-local ./bin/)"):
        oras = Bash("oras\nv1.3.0")

    # Producer Flow
    producer_user >> Edge(label="1. Execute") >> publish
    publish >> Edge(label="2. Call") >> create_content
    create_content >> Edge(label="3. Read") >> template
    create_content >> Edge(label="4. Generate") >> staging
    publish >> Edge(label="5. Call") >> push_artifact
    push_artifact >> Edge(label="6. Read") >> staging
    push_artifact >> Edge(label="7. Use") >> oras
    oras >> Edge(label="8. Push\n(v1.0.0, latest)", color="blue", style="bold") >> registry
    registry >> Edge(label="9. Store") >> artifacts
    registry >> Edge(label="10. Store") >> manifest

    # Consumer Flow - Daemon
    daemon >> Edge(label="11. Poll\n(30s interval)", color="green") >> monitor
    monitor >> Edge(label="12. Use") >> oras
    oras >> Edge(label="13. Query Tags", color="green") >> registry
    registry >> Edge(label="14. Return\nAvailable\nVersions", color="green") >> oras
    oras >> Edge(label="15. Check") >> state

    # Consumer Flow - Pull
    monitor >> Edge(label="16. Detect\nNew Version", color="orange", style="bold") >> pull_artifact
    pull_artifact >> Edge(label="17. Use") >> oras
    oras >> Edge(label="18. Pull\nArtifact", color="orange", style="bold") >> registry
    registry >> Edge(label="19. Return\nContent", color="orange", style="bold") >> oras
    oras >> Edge(label="20. Save") >> artifacts_dir
    pull_artifact >> Edge(label="21. Update") >> state
    daemon >> Edge(label="22. Log") >> logs

    # Application Usage
    artifacts_dir >> Edge(label="23. Read\nJSON Content", color="purple") >> consumer_app

print("✓ Architecture diagram generated: docs/oras_architecture.png")
