#!/usr/bin/env python3
"""
Generate data flow diagram showing content lifecycle
"""

from diagrams import Diagram, Cluster, Edge
from diagrams.programming.language import Bash
from diagrams.generic.storage import Storage
from diagrams.onprem.container import Docker
from diagrams.generic.database import SQL
from diagrams.generic.compute import Rack
import os

# Set output directory
output_dir = os.path.dirname(os.path.abspath(__file__))

# Graph attributes
graph_attr = {
    "fontsize": "16",
    "bgcolor": "white",
    "pad": "0.5",
    "splines": "curved",
    "nodesep": "1.0",
    "ranksep": "2.0"
}

node_attr = {
    "fontsize": "12",
    "height": "1.2",
    "width": "2.0"
}

with Diagram(
    "ORAS PoC - Data Flow & State Management",
    filename=os.path.join(output_dir, "oras_dataflow"),
    show=False,
    direction="LR",
    graph_attr=graph_attr,
    node_attr=node_attr,
    outformat="png"
):

    # Input
    with Cluster("Content Source"):
        template = Storage("content-template.json\n\n{{UUID}}\n{{VERSION}}\n{{TIMESTAMP}}\n{{ENVIRONMENT}}")

    # Processing
    with Cluster("Content Generation"):
        generator = Bash("create-content.sh\n\nSubstitutes Variables\nValidates JSON")
        staging = Storage("Staging Area\n\nv1.0.0.json\nv1.1.0.json\nv2.0.0.json")

    # Registry Storage
    with Cluster("OCI Registry (Immutable Storage)"):
        registry = Docker("Zot Registry")

        with Cluster("Artifact Layers"):
            manifest = SQL("Manifest\n\nArtifact Type\nAnnotations\nDigest")
            blob = Storage("Blob Storage\n\nJSON Content\nsha256:...")

        with Cluster("Tag Management"):
            version_tags = Storage("Version Tags\n\nv1.0.0\nv1.1.0\nv2.0.0")
            latest_tag = Storage("Latest Tag\n\nPoints to v2.0.0")

    # Consumer State
    with Cluster("Consumer State Management"):
        state_file = Storage("State File\n\nlast-version.txt\n'v2.0.0'")

        with Cluster("State Transitions"):
            state_empty = Bash("No Version\n(initial state)")
            state_v1 = Bash("v1.0.0\n(first pull)")
            state_v2 = Bash("v1.1.0\n(updated)")
            state_v3 = Bash("v2.0.0\n(current)")

    # Consumer Storage
    with Cluster("Downloaded Artifacts"):
        artifacts = Storage("Artifact Directory\n\nartifacts/v1.0.0/\nartifacts/v1.1.0/\nartifacts/v2.0.0/")

    # Application
    with Cluster("Application Layer"):
        app = Rack("Application\n\nReads Latest Content\nApplies Configuration")

    # Monitoring
    with Cluster("Monitoring & Logs"):
        daemon_log = Storage("Daemon Log\n\nTimestamp\nVersion Detection\nPull Events\nErrors")

    # Data Flow - Producer Side
    template >> Edge(label="Read Template", color="blue") >> generator
    generator >> Edge(label="Generate\nVersioned JSON", color="blue", style="bold") >> staging
    staging >> Edge(label="Push via ORAS\n(artifact-type:\napplication/vnd.poc.content.v1+json)", color="blue", style="bold") >> registry
    registry >> Edge(label="Store") >> manifest
    registry >> Edge(label="Store") >> blob
    registry >> Edge(label="Tag") >> version_tags
    registry >> Edge(label="Update") >> latest_tag

    # Data Flow - Consumer Side
    version_tags >> Edge(label="Query\nAvailable Versions", color="green") >> state_file
    latest_tag >> Edge(label="Compare with\nLast Pulled", color="green") >> state_file

    # State transitions
    state_empty >> Edge(label="Pull v1.0.0", color="orange") >> state_v1
    state_v1 >> Edge(label="Pull v1.1.0", color="orange") >> state_v2
    state_v2 >> Edge(label="Pull v2.0.0", color="orange") >> state_v3

    # Pull flow
    state_file >> Edge(label="Trigger Pull\nif New Version", color="orange", style="bold") >> registry
    registry >> Edge(label="Download\nArtifact", color="orange", style="bold") >> artifacts
    artifacts >> Edge(label="Update\nState", color="orange") >> state_v3

    # Application usage
    artifacts >> Edge(label="Read JSON\nContent", color="purple", style="bold") >> app

    # Logging
    state_file >> Edge(label="Log Events", color="gray", style="dashed") >> daemon_log
    artifacts >> Edge(label="Log Success", color="gray", style="dashed") >> daemon_log

print("✓ Data flow diagram generated: docs/oras_dataflow.png")
