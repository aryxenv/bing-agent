import os
from azure.identity import DefaultAzureCredential
from azure.ai.projects import AIProjectClient
from dotenv import load_dotenv
from openai import NOT_GIVEN

load_dotenv()

AGENT_NAME = "MicrosoftDocsAgent"

project = AIProjectClient(
    endpoint=os.environ["PROJECT_ENDPOINT"],
    credential=DefaultAzureCredential(),
)


openai = project.get_openai_client()

previous_id = NOT_GIVEN  # no previous response yet

while True:
    input_text = input("Enter your question (or 'exit' to quit): ")
    if input_text.lower() == "exit":
        break

    stream = openai.responses.create(
        stream=True,
        input=input_text,
        previous_response_id=previous_id,
        extra_body={"agent_reference": {"name": AGENT_NAME, "type": "agent_reference"}},
    )

    for event in stream:
        if event.type == "response.output_text.delta":
            print(event.delta, end="")
        elif event.type == "response.completed":
            previous_id = event.response.id
        elif event.type == "response.output_item.done" and event.item.type == "message":
            content = event.item.content[-1]
            if content.type == "output_text":
                for a in content.annotations:
                    if a.type == "url_citation":
                        print(f"\n[{a.url}]  ({a.start_index}–{a.end_index})")

    print("\n")  # new line
