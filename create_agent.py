import os
from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient
from azure.ai.projects.models import (
    PromptAgentDefinition,
    BingCustomSearchPreviewTool,
    BingCustomSearchToolParameters,
    BingCustomSearchConfiguration,
)
from dotenv import load_dotenv

load_dotenv()

project = AIProjectClient(
    endpoint=os.environ["PROJECT_ENDPOINT"],
    credential=DefaultAzureCredential(),
)

conn = project.connections.get(
    "bing-custom"
)  # conn.type -> "GroundingWithCustomSearch"

tool = BingCustomSearchPreviewTool(
    bing_custom_search_preview=BingCustomSearchToolParameters(
        search_configurations=[
            BingCustomSearchConfiguration(
                project_connection_id=conn.id,
                instance_name="docsonly",
                count=5,  # unique to bing custom search tool, others available too but not applicable to a docs agent
            )
        ]
    )
)

agent = project.agents.create_version(
    agent_name="MicrosoftDocsAgent",
    definition=PromptAgentDefinition(
        model=os.environ["MODEL_DEPLOYMENT_NAME"],
        instructions="Answer using the approved documentation sources. Always cite.",
        tools=[tool],
    ),
)
