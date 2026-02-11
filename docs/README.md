# Architecture Diagrams

This directory contains architecture diagrams for the ORAS-based JSON Content Transfer PoC.

## Diagrams

### 1. Architecture Overview (`oras_architecture.png`)

**Purpose**: Shows the complete system architecture with all components and their interactions.

**Components**:
- **Producer Cluster**: Content creation and publishing scripts
- **OCI Registry**: Zot registry for storing versioned artifacts
- **Consumer Cluster**: Monitoring and retrieval scripts
- **ORAS CLI**: Shared tool for OCI operations

**Data Flow**:
1. Producer creates JSON from template
2. Producer pushes to registry via ORAS
3. Registry stores as OCI artifact with versions
4. Consumer polls registry for new versions
5. Consumer auto-pulls when new version detected
6. Application uses downloaded content

**Use Case**: Understanding the overall system design and component relationships.

---

### 2. Workflow Sequence (`oras_workflow.png`)

**Purpose**: Illustrates the complete workflow sequence across 8 phases.

**Phases**:
1. **Setup**: Install ORAS, start registry, verify
2. **Content Creation**: Generate versioned JSON from template
3. **Artifact Push**: Push to registry with version tags
4. **Monitoring Setup**: Start consumer daemon
5. **Version Detection**: Daemon queries registry and compares versions
6. **Auto-Pull**: Download new content automatically
7. **Application Usage**: App reads and uses content
8. **Update Cycle**: Continuous monitoring for new versions

**Use Case**: Understanding the step-by-step flow from setup to continuous operation.

---

### 3. Data Flow & State Management (`oras_dataflow.png`)

**Purpose**: Shows how data flows through the system and how state is managed.

**Key Elements**:
- **Content Source**: Template with variable placeholders
- **Processing**: Variable substitution and JSON generation
- **Registry Storage**: Immutable artifact storage with tags
- **State Transitions**: Consumer state evolution (empty → v1.0.0 → v1.1.0 → v2.0.0)
- **Downloaded Artifacts**: Local artifact cache
- **Application Layer**: Content consumption
- **Monitoring**: Logging and event tracking

**Use Case**: Understanding data lifecycle, state management, and version tracking.

---

## Generating Diagrams

### Prerequisites

```bash
# Install Graphviz (required for rendering)
brew install graphviz

# Install Python dependencies
pipenv install
```

### Generate All Diagrams

```bash
# Architecture overview
pipenv run python docs/generate_architecture_diagram.py

# Workflow sequence
pipenv run python docs/generate_detailed_workflow.py

# Data flow
pipenv run python docs/generate_dataflow_diagram.py
```

### Generate Single Diagram

```bash
# Example: architecture overview
pipenv run python docs/generate_architecture_diagram.py
```

## Customizing Diagrams

Each diagram script is a standalone Python file that can be customized:

1. **`generate_architecture_diagram.py`**: Modify components, clusters, or connections
2. **`generate_detailed_workflow.py`**: Add/remove phases or steps
3. **`generate_dataflow_diagram.py`**: Adjust data flow paths or state transitions

### Example Customization

```python
# Edit generate_architecture_diagram.py

# Change colors
Edge(label="Push", color="red", style="bold")

# Add new component
with Cluster("New Component"):
    new_script = Bash("new-script.sh")

# Change layout
direction="TB"  # Top to Bottom instead of Left to Right
```

## Color Legend

The diagrams use consistent color coding:

- **Blue**: Producer operations (create, push)
- **Green**: Consumer monitoring operations (poll, query)
- **Orange**: Consumer pull operations (download, update)
- **Purple**: Application usage (read, apply)
- **Gray/Dashed**: Logging and monitoring

## Diagram Details

### Architecture Overview
- **Format**: PNG
- **Layout**: Left to Right (LR)
- **Focus**: Component relationships and data flow
- **Complexity**: Medium - shows all major components

### Workflow Sequence
- **Format**: PNG
- **Layout**: Top to Bottom (TB)
- **Focus**: Step-by-step execution flow
- **Complexity**: High - shows all 8 phases in sequence

### Data Flow
- **Format**: PNG
- **Layout**: Left to Right (LR)
- **Focus**: Data transformation and state changes
- **Complexity**: Medium-High - shows data lifecycle

## File Sizes

All diagrams are optimized PNG images:
- `oras_architecture.png`: ~330 KB
- `oras_workflow.png`: ~400 KB (estimated)
- `oras_dataflow.png`: ~350 KB (estimated)

## Using in Documentation

### Markdown

```markdown
![Architecture Overview](docs/oras_architecture.png)
```

### HTML

```html
<img src="docs/oras_architecture.png" alt="Architecture Overview" width="800">
```

### Presentations

The PNG images can be directly imported into:
- PowerPoint
- Keynote
- Google Slides
- LaTeX Beamer

## Tools Used

- **Python Diagrams Library**: https://diagrams.mingrammer.com/
- **Graphviz**: https://graphviz.org/
- **Pipenv**: Python dependency management

## Updating Diagrams

When the architecture changes:

1. Edit the corresponding Python script
2. Regenerate the diagram: `pipenv run python docs/generate_*.py`
3. Commit both the script and the generated PNG

## Troubleshooting

### Error: "Graphviz not found"

```bash
brew install graphviz
```

### Error: "diagrams module not found"

```bash
pipenv install diagrams
```

### Diagram not rendering correctly

Try adjusting graph attributes:
```python
graph_attr = {
    "nodesep": "1.0",  # Increase node separation
    "ranksep": "2.0",  # Increase rank separation
}
```

## Additional Resources

- [Python Diagrams Documentation](https://diagrams.mingrammer.com/docs/getting-started/installation)
- [Graphviz Documentation](https://graphviz.org/documentation/)
- [ORAS Documentation](https://oras.land/)
- [OCI Artifacts Specification](https://github.com/opencontainers/artifacts)

---

**Generated**: 2026-02-10
**Tool Version**: diagrams 0.23.4
**Graphviz Version**: 14.1.2
