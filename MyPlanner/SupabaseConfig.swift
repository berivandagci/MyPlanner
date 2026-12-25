import Foundation
import Supabase

enum SupabaseConfig {
    static let client: SupabaseClient = {
        guard
            let urlString = Bundle.main.object(
                forInfoDictionaryKey: "SUPABASE_URL"
            ) as? String,
            let url = URL(string: urlString),
            let key = Bundle.main.object(
                forInfoDictionaryKey: "SUPABASE_PUBLISHABLE_KEY"
            ) as? String
        else {
            fatalError("Supabase configuration is missing.")
        }

        return SupabaseClient(
            supabaseURL: url,
            supabaseKey: key
        )
    }()
}
