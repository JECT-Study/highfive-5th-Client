# 앱 링크에는 업로드용 키가 아니라 Play에서 최종 APK에 서명한 인증서가 필요하다.
require "google/apis/androidpublisher_v3"
require "googleauth"
require "stringio"

module PlayAppLinks
  def self.fingerprints(publisher, package_name, version)
    result = publisher.list_generatedapks(
      package_name, version, fields: "generatedApks(certificateSha256Hash)"
    )
    Array(result.generated_apks).filter_map do |apk|
      digest = apk.certificate_sha256_hash.to_s.delete(":").upcase
      digest.scan(/../).join(":") if digest.match?(/\A[0-9A-F]{64}\z/)
    end.uniq
  end

  # 배포 성공 여부는 업로드 결과로 판단한다. 인증 정보나 API 응답은 출력하지 않는다.
  def self.report(package_name, version)
    publisher = Google::Apis::AndroidpublisherV3::AndroidPublisherService.new
    publisher.authorization = Google::Auth::ServiceAccountCredentials.make_creds(
      json_key_io: StringIO.new(ENV.fetch("PLAY_SERVICE_ACCOUNT_JSON")),
      scope: "https://www.googleapis.com/auth/androidpublisher"
    )
    publisher.request_options.retries = 2
    digests = fingerprints(publisher, package_name, version)
    if digests.empty?
      warn "::warning::Play 서명 지문이 아직 준비되지 않았습니다. 앱 링크 설정을 확인해 주세요."
    else
      digests.each { |digest| puts "Play app signing SHA-256 (#{package_name}) #{digest}" }
    end
  rescue StandardError => e
    warn "::warning::Play 앱 서명 지문 조회 실패 (#{e.class}). 업로드는 완료되었습니다."
  end
end
