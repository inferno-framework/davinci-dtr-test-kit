require 'davinci_dtr_test_kit/full_ehr/v2.2.0/standard/dtr_full_ehr_workflow_standard_group'

RSpec.describe DaVinciDTRTestKit::DTRFullEHRV220WorkflowStandard do # rubocop:disable RSpec/SpecFilePathFormat
  let(:suite_id) { 'dtr_full_ehr_v220' }

  # 2.1 as it is mounted in the suite, and its copy of the interaction wait test, which carries the
  # group's config.
  let(:mounted_group) do
    suite = Inferno::Repositories::TestSuites.new.find(suite_id)
    workflows_group = suite.groups.find { |group| group.id.to_s.end_with?('questionnaire_workflows') }
    workflows_group.groups.find { |group| group.id.to_s.end_with?('dtr_full_ehr_v220_workflow_standard') }
  end
  let(:wait_test) do
    mounted_group.groups.first.tests.find do |test|
      test.id.to_s.end_with?('dtr_full_ehr_v220_standard_interaction_wait')
    end
  end

  let(:package_bundle) do
    DaVinciDTRTestKit::FixtureLoader.instance[wait_test.config.options[:qp_response_template_fixture]]
      .parameter.first.resource
  end
  let(:questionnaire) { package_bundle.entry.map(&:resource).grep(FHIR::Questionnaire).first }

  def item_expression(item, extension_name)
    item.extension.find { |extension| extension.url.end_with?("sdc-questionnaire-#{extension_name}") }&.value
  end

  it 'keeps the standard interaction, rendering attestation, and package checks, then adds the behavior attestations' do
    expect(mounted_group.groups.map(&:title))
      .to eq(['Interaction', '$questionnaire-package', 'Standard Questionnaire Behavior'])
    expect(mounted_group.groups.first.tests.map { |test| test.id.to_s.split('-').last })
      .to eq(%w[dtr_full_ehr_v220_standard_interaction_wait dtr_full_ehr_v220_ui_display_and_interaction])
    expect(mounted_group.groups.last.tests.map { |test| test.id.to_s.split('-').last })
      .to eq(%w[dtr_full_ehr_v220_standard_expression_population_attestation
                dtr_full_ehr_v220_standard_validation_flagged_attestation
                dtr_full_ehr_v220_standard_form_updates_attestation
                dtr_full_ehr_v220_standard_user_marks_complete_attestation])
  end

  it "uses Inferno's Standard Questionnaire rather than tester-provided templates" do
    expect(wait_test.config.options[:qp_response_template_fixture])
      .to eq(File.join('standard', 'parameters_questionnaire_standard.json'))
    expect(mounted_group.inputs).to be_empty
  end

  it 'links the interaction wait to the requirement to support standard Questionnaires' do
    expect(wait_test.verifies_requirements).to eq(['hl7.fhir.us.davinci-dtr_2.2.0@spec-16'])
  end

  it 'gives the tester the steps to follow and asks them to attest true or false to having followed them' do
    result = run(wait_test, { client_id: 'standard_group_spec_client_id' })

    expect(result.result).to eq('wait'), result.result_message
    expect(result.result_message)
      .to start_with("Inferno will wait while the tester uses the DTR client to complete Inferno's Standard")
    expect(result.result_message).to include('**Add a Comment?**: answer yes')
    expect(result.result_message).to include(
      "I attest that Inferno's Standard Questionnaire was completed and saved to the EHR following the steps " \
      'described above.'
    )
    token = 'token=standard_group_spec_client_id'
    expect(result.result_message)
      .to match(%r{\[Click here\]\(\S+/resume_pass\?#{token}\) if the above statement is \*\*true\*\*})
    expect(result.result_message)
      .to match(%r{\[Click here\]\(\S+/resume_fail\?#{token}\) if the above statement is \*\*false\*\*})
  end

  it 'returns a standard Questionnaire with no meta.profile and a starting QuestionnaireResponse' do
    expect(questionnaire.meta).to be_nil
    expect(questionnaire.extension.map(&:url))
      .to eq(['http://hl7.org/fhir/uv/sdc/StructureDefinition/sdc-questionnaire-launchContext'])

    questionnaire_response = package_bundle.entry.map(&:resource).grep(FHIR::QuestionnaireResponse).first
    expect(questionnaire_response.questionnaire).to eq(questionnaire.url)
    expect(questionnaire_response.status).to eq('in-progress')
  end

  it 'has one item each with an initialExpression, candidateExpression, and calculatedExpression using FHIRPath' do
    items = questionnaire.item.index_by(&:linkId)
    expect(items.keys).to eq(%w[last-name first-name full-name add-comment comment])

    initial = item_expression(items['last-name'], 'initialExpression')
    candidate = item_expression(items['first-name'], 'candidateExpression')
    calculated = item_expression(items['full-name'], 'calculatedExpression')
    expect([initial, candidate, calculated].map(&:language)).to all(eq('text/fhirpath'))
    expect(initial.expression).to eq('%patient.name.first().family')
    expect(candidate.expression).to eq('%patient.name.given')
    expect(calculated.expression).to include("linkId = 'first-name'", "linkId = 'last-name'")
    expect(items['full-name'].readOnly).to be(true)
  end

  it 'has required items to validate, including one that is only enabled by another answer' do
    items = questionnaire.item.index_by(&:linkId)
    expect(items.values.select(&:required).map(&:linkId)).to eq(%w[last-name first-name comment])

    enable_when = items['comment'].enableWhen.first
    expect(enable_when.question).to eq('add-comment')
    expect(enable_when.operator).to eq('=')
    expect(enable_when.answerBoolean).to be(true)
  end
end
